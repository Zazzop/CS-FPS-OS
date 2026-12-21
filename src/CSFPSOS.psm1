#requires -Version 5.1
# CS-FPS-OS engine.
#  * Each step records what it changes in a JSON backup before moving on, so Invoke-CsRestore can
#    put it back. AppX removal is the only change that is not undone.
#  * Preview mode runs every step read-only and prints what would change.
#  * Backups live in an Administrators/SYSTEM-only folder and are validated against the profile
#    before Restore applies them, so a planted backup cannot be used to write arbitrary settings.
#  * Power plans are deliberately never touched.

Set-StrictMode -Version 2
$script:BackupDir = Join-Path $env:ProgramData 'CS-FPS-OS'
$script:AllSteps  = @('Services', 'Tweaks', 'Tasks', 'Network', 'CS2', 'Apps')
$script:Preview   = $false
$script:HwCache   = @{}
$script:QosName   = 'CS-FPS-OS CS2'
$script:RestoreFailed = 0
$script:SidAdmins = New-Object System.Security.Principal.SecurityIdentifier 'S-1-5-32-544'
$script:SidSystem = New-Object System.Security.Principal.SecurityIdentifier 'S-1-5-18'

function Get-CsProfile { Import-PowerShellDataFile (Join-Path $PSScriptRoot 'profile.psd1') }

function Write-Step([string]$Text) { Write-Host "`n== $Text" -ForegroundColor Cyan }
function Write-Ok([string]$Text)   { if ($script:Preview) { Write-Host "  [~] would: $Text" -ForegroundColor Magenta } else { Write-Host "  [+] $Text" -ForegroundColor Green } }
function Write-Skip([string]$Text) { Write-Host "  [-] $Text" -ForegroundColor DarkGray }
function Write-Bad([string]$Text)  { Write-Host "  [!] $Text" -ForegroundColor Yellow }

function Get-CsRegValue([string]$Path, [string]$Name) {
    if (-not (Test-Path $Path)) { return $null }
    (Get-Item -Path $Path).GetValue($Name, $null)
}

# Case-insensitive match that does not depend on the user's culture. With -match, a Turkish
# (tr-TR) system lowercases "FACEIT" to "faceıt" and the pattern "faceit" never matches.
function Test-CsMatch([string]$Text, [string]$Pattern) {
    [regex]::IsMatch($Text, $Pattern, [Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant')
}

function Test-CsAdmin {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

# HKCU tweaks land in the profile of the account that runs the script. When a standard user
# elevates with someone else's admin password, that is the wrong profile.
function Get-CsUserMismatch {
    try {
        $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $shell = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | Select-Object -First 1
        if (-not $shell) { return $null }
        $owner = Invoke-CimMethod -InputObject $shell -MethodName GetOwnerSid -ErrorAction Stop
        if ($owner.Sid -and $owner.Sid -ne $sid) {
            $o = Invoke-CimMethod -InputObject $shell -MethodName GetOwner -ErrorAction Stop
            return "$($o.Domain)\$($o.User)"
        }
    } catch { Write-Verbose "User check skipped: $($_.Exception.Message)" }
    $null
}

# ---------------------------------------------------------------- backup storage (hardened)
function Initialize-CsBackupDir {
    if (-not (Test-Path $script:BackupDir)) { New-Item -ItemType Directory -Path $script:BackupDir | Out-Null }
    # ProgramData lets every user create files in subfolders. Lock ours to Administrators + SYSTEM,
    # without inheritance, so a non-admin cannot plant a backup for Restore to apply.
    $acl = New-Object System.Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in $script:SidAdmins, $script:SidSystem) {
        $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($sid, 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    $acl.SetOwner($script:SidAdmins)
    Set-Acl -Path $script:BackupDir -AclObject $acl
}

function Test-CsTrustedFile([string]$Path) {
    $owner = (Get-Acl $Path).GetOwner([System.Security.Principal.SecurityIdentifier])
    $owner -eq $script:SidAdmins -or $owner -eq $script:SidSystem
}

function New-CsState([string[]]$Steps) {
    [pscustomobject]@{
        File        = Join-Path $script:BackupDir ("backup-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
        Version     = 2
        Created     = (Get-Date).ToString('s')
        Computer    = $env:COMPUTERNAME
        Steps       = $Steps
        Registry    = New-Object System.Collections.ArrayList
        Services    = New-Object System.Collections.ArrayList
        Tasks       = New-Object System.Collections.ArrayList
        Defender    = New-Object System.Collections.ArrayList
        NicProps    = New-Object System.Collections.ArrayList
        NicBindings = New-Object System.Collections.ArrayList
        NicPower    = New-Object System.Collections.ArrayList
        QosPolicies = New-Object System.Collections.ArrayList
        Features    = New-Object System.Collections.ArrayList
        AppxRemoved = New-Object System.Collections.ArrayList
    }
}

function Save-CsState($State) {
    if ($script:Preview) { return }
    $State | ConvertTo-Json -Depth 6 | Set-Content -Path $State.File -Encoding UTF8
    $acl = Get-Acl $State.File; $acl.SetOwner($script:SidAdmins); Set-Acl -Path $State.File -AclObject $acl
}

# ---------------------------------------------------------------- primitives (preview-aware)
function Set-CsRegValue {
    param($State, [string]$Path, [string]$Name, [string]$Kind, $Value)
    $existed = $false; $oldKind = $null; $old = $null
    if (Test-Path $Path) {
        $key = Get-Item -Path $Path
        if ($key.GetValueNames() -contains $Name) {
            $existed = $true
            $oldKind = $key.GetValueKind($Name).ToString()
            $old = $key.GetValue($Name, $null, 'DoNotExpandEnvironmentNames')
            if ($old -is [byte[]]) { $old = [int[]]$old }
        }
    }
    if ($Kind -eq 'Binary') { $Value = [byte[]]$Value }
    if ($Kind -eq 'DWord' -and $Value -is [long]) { $Value = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$Value), 0) }
    if ($existed -and $oldKind -eq $Kind -and "$(@($old) -join ',')" -eq "$(@($Value) -join ',')") { return $false }   # already set
    if ($script:Preview) { return $true }
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name $Name -PropertyType $Kind -Value $Value -Force | Out-Null
    if ($State) {
        [void]$State.Registry.Add([pscustomobject]@{ Path = $Path; Name = $Name; Existed = $existed; Kind = $oldKind; Value = $old })
    }
    $true
}

# A few service keys (DPS, TrkWks, WdiServiceHost, WdiSystemHost) are read-only even for administrators.
# The service manager may still accept the change.
function Set-CsServiceStartValue([string]$Name, [int]$Start) {
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    try { Set-ItemProperty -Path $key -Name Start -Value $Start -Type DWord -ErrorAction Stop }
    catch {
        $mode = @{ 2 = 'auto'; 3 = 'demand'; 4 = 'disabled' }[$Start]
        if (-not $mode) { throw }
        & sc.exe config $Name start= $mode | Out-Null
        if ((Get-CsRegValue $key 'Start') -ne $Start) { throw }
    }
}

function Set-CsServiceStart {
    param($State, [string]$Name, [int]$Start = 4, [switch]$UserTemplate)
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    if (-not (Test-Path $key)) { return $false }
    $oldStart = Get-CsRegValue $key 'Start'
    $oldFlags = Get-CsRegValue $key 'UserServiceFlags'
    if ($oldStart -eq $Start -and (-not $UserTemplate -or $oldFlags -eq 0)) { return $false }
    if ($script:Preview) { Write-Ok "disable $Name"; return $true }
    try {
        Set-CsServiceStartValue $Name $Start
        if ($UserTemplate) { Set-ItemProperty -Path $key -Name UserServiceFlags -Value 0 -Type DWord -ErrorAction Stop }
    } catch {
        Write-Bad "$Name : $($_.Exception.Message.Trim())"
        return $false
    }
    if ($State) {
        [void]$State.Services.Add([pscustomobject]@{ Name = $Name; Start = $oldStart; UserTemplate = [bool]$UserTemplate; UserServiceFlags = $oldFlags })
    }
    $true
}

# ---------------------------------------------------------------- hardware detection (cached per run)
function Get-CsSteamLibraries {
    $roots = @()
    $steam = Get-CsRegValue 'HKCU:\Software\Valve\Steam' 'SteamPath'
    if (-not $steam) { $steam = Get-CsRegValue 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' 'InstallPath' }
    if ($steam) {
        $steam = $steam -replace '/', '\'
        $roots += $steam
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
                $roots += ($m.Groups[1].Value -replace '\\\\', '\')
            }
        }
    }
    $roots | Select-Object -Unique
}

function Get-CsCs2Exe {
    foreach ($lib in Get-CsSteamLibraries) {
        $exe = Join-Path $lib 'steamapps\common\Counter-Strike Global Offensive\game\bin\win64\cs2.exe'
        if (Test-Path $exe) { return $exe }
    }
    $null
}

function Get-CsPhysicalAdapters {
    @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -ne 'Disabled' })
}

function Test-CsWireless($Adapter) {
    $Adapter.NdisPhysicalMedium -in 1, 8, 9 -or (Test-CsMatch $Adapter.InterfaceDescription 'Wi-?Fi|Wireless|WLAN|802\.11|WWAN|Mobile Broadband')
}

function Test-CsTouch {
    if (-not ('CsFpsOs.User32' -as [type])) {
        Add-Type -Namespace CsFpsOs -Name User32 -MemberDefinition '[DllImport("user32.dll")] public static extern int GetSystemMetrics(int nIndex);'
    }
    # SM_DIGITIZER (94): integrated/external touch (0x01, 0x02) or pen (0x04, 0x08).
    ([CsFpsOs.User32]::GetSystemMetrics(94) -band 0x0F) -ne 0
}

function Test-CsHardware([string]$Kind) {
    if ($script:HwCache.ContainsKey($Kind)) { return $script:HwCache[$Kind] }
    $r = switch ($Kind) {
        'Printer'   { [bool](Get-Printer -ErrorAction SilentlyContinue | Where-Object { -not (Test-CsMatch $_.Name 'PDF|XPS|OneNote|Fax') }) }
        'Bluetooth' { [bool](Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match '^(BTHENUM|BTHLE|BTHLEDEVICE)\\' }) }
        'Laptop'    { [bool](Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) }
        'Wifi'      { (Test-CsHardware 'Laptop') -or [bool](Get-CsPhysicalAdapters | Where-Object { $_.Status -eq 'Up' -and (Test-CsWireless $_) }) }
        'Touch'     { Test-CsTouch }
        'XboxPad'   { [bool](Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { Test-CsMatch $_.FriendlyName 'Xbox' }) }
        'Hdd'       {
            try {
                $n = (Get-Partition -DriveLetter $env:SystemDrive[0] -ErrorAction Stop).DiskNumber
                [bool](Get-PhysicalDisk -ErrorAction Stop | Where-Object { $_.DeviceId -eq "$n" -and $_.MediaType -eq 'HDD' })
            } catch { $false }
        }
        'Domain'    { [bool](Get-CimInstance Win32_ComputerSystem).PartOfDomain }
        default     { $true }
    }
    $script:HwCache[$Kind] = [bool]$r
    [bool]$r
}

# ---------------------------------------------------------------- steps
function Test-CsOption($O, [string]$Name) { [bool]($O.ContainsKey($Name) -and $O[$Name]) }

function Step-Services($State, $P, $O) {
    Write-Step 'Services'
    $svc = @($P.Services); $user = @($P.UserServices)
    foreach ($g in $P.Groups) {
        if ((Test-CsOption $O "Keep$($g.Detect)") -or (Test-CsHardware $g.Detect)) { Write-Skip "$($g.Name): needed on this PC, kept"; continue }
        $svc += $g.Services; $user += $g.UserServices
        Write-Host "  [*] $($g.Name): not needed on this PC" -ForegroundColor White
    }
    $n = 0
    foreach ($s in $svc)  { if ($P.Protected -notcontains $s -and (Set-CsServiceStart $State $s 4)) { $n++ } }
    foreach ($s in $user) { if ($P.Protected -notcontains $s -and (Set-CsServiceStart $State $s 4 -UserTemplate)) { $n++ } }
    Write-Ok "$n services disabled (active after reboot)"
}

function Step-Tweaks($State, $P, $O) {
    Write-Step 'System tweaks: telemetry, svchost grouping, Search, Widgets, Copilot, Game Bar, mouse, visuals'
    $n = 0
    $values = @($P.Registry)
    if (Test-CsOption $O 'KeepOneDrive') { $values = @($values | Where-Object { $_.Path -notlike '*\Windows\OneDrive' }); Write-Skip 'OneDrive sync: kept' }
    foreach ($r in $values) { if (Set-CsRegValue $State $r.Path $r.Name $r.Kind $r.Value) { $n++ } }
    Write-Ok "$n of $($values.Count) values changed (the rest were already set)"
    # DISM throws a terminating error without admin rights (preview) or on editions without Recall.
    $feat = try { Get-WindowsOptionalFeature -Online -FeatureName 'Recall' -ErrorAction Stop } catch { $null }
    if ($feat -and $feat.State -eq 'Enabled') {
        if (-not $script:Preview) {
            Disable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction SilentlyContinue | Out-Null
            [void]$State.Features.Add('Recall')
        }
        Write-Ok 'Recall off'
    }
}

function Get-CsTaskTargets($P, [bool]$KeepOneDrive = $false) {
    $patterns = @($P.TaskPatterns | Where-Object { -not ($KeepOneDrive -and $_ -like 'OneDrive*') })
    $all = @(Get-ScheduledTask -ErrorAction SilentlyContinue)
    $named = foreach ($full in $P.Tasks) {
        $i = $full.LastIndexOf('\')
        $all | Where-Object { $_.TaskPath -eq $full.Substring(0, $i + 1) -and $_.TaskName -eq $full.Substring($i + 1) }
    }
    @($named) + @($all | Where-Object { $tn = $_.TaskName; $_.TaskPath -eq '\' -and @($patterns | Where-Object { $tn -like $_ }).Count })
}

function Step-Tasks($State, $P, $O) {
    Write-Step 'Scheduled tasks'
    $t = 0
    $keepOneDrive = Test-CsOption $O 'KeepOneDrive'
    foreach ($task in Get-CsTaskTargets $P $keepOneDrive) {
        if ($task.State -eq 'Disabled') { continue }
        if ($script:Preview) { Write-Ok "disable task $($task.TaskPath)$($task.TaskName)"; $t++; continue }
        try {
            Disable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
            [void]$State.Tasks.Add(@{ Path = $task.TaskPath; Name = $task.TaskName }); $t++
        } catch { Write-Bad "$($task.TaskPath)$($task.TaskName): $($_.Exception.Message.Trim())" }
    }
    Write-Ok "$t tasks disabled"

    Write-Step 'Startup apps (kept: game, voice, drivers, peripherals, security/VPN, OEM tools)'
    $keep = '\b(?:' + $P.StartupKeep + $(if ($keepOneDrive) { '|onedrive' }) + ')'   # word start only: "rog" must not match "Program Files"
    $off = [byte[]](3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    foreach ($r in Get-CsRunKeys) {
        if (-not (Test-Path $r.Run)) { continue }
        $key = Get-Item $r.Run
        foreach ($name in $key.GetValueNames()) {
            if (-not $name) { continue }
            if (Test-CsMatch "$name $($key.GetValue($name))" $keep) { Write-Skip "kept: $name"; continue }
            if (Set-CsRegValue $State $r.Approved $name 'Binary' $off) { Write-Ok "startup off: $name" }
        }
    }
}

function Get-CsRunKeys {
    @(
        @{ Run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run' }
        @{ Run = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run' }
        @{ Run = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32' }
    )
}

function Step-Network($State, $P, $O) {
    Write-Step 'Network adapters'
    $adapters = Get-CsPhysicalAdapters
    if (-not $adapters) { Write-Skip 'No physical network adapter found'; return }
    $domain = Test-CsHardware 'Domain'
    foreach ($a in $adapters) {
        $kind = if (Test-CsWireless $a) { 'wireless' } else { 'wired' }
        Write-Host "  $($a.Name) - $($a.InterfaceDescription) ($kind)" -ForegroundColor White
        $id = @{ Adapter = $a.Name; Guid = "$($a.InterfaceGuid)" }

        # Advanced properties by keyword: only when present and the value is accepted.
        foreach ($kw in $P.NicProperties.Keys) {
            $prop = Get-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword $kw -ErrorAction SilentlyContinue
            if (-not $prop) { continue }
            $want = [string]$P.NicProperties[$kw]
            $cur  = [string](@($prop.RegistryValue)[0])
            if ($cur -eq $want) { continue }
            $valid = @($prop.ValidRegistryValues)
            if ($valid.Count -and $valid -notcontains $want) { continue }
            if (-not $script:Preview) {
                try { Set-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword $kw -RegistryValue $want -NoRestart -ErrorAction Stop }
                catch { Write-Bad "$kw : $($_.Exception.Message.Trim())"; continue }
                [void]$State.NicProps.Add($id + @{ Keyword = $kw; Value = $cur })
            }
            Write-Ok "$($prop.DisplayName): $($prop.DisplayValue) -> $want"
        }

        # Windows may switch the adapter off to save power.
        try {
            $pm = Get-NetAdapterPowerManagement -Name $a.Name -ErrorAction Stop
            if ("$($pm.AllowComputerToTurnOffDevice)" -eq 'Enabled') {
                if (-not $script:Preview) {
                    Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice Disabled -NoRestart -ErrorAction Stop
                    [void]$State.NicPower.Add($id + @{ Value = 'Enabled' })
                }
                Write-Ok 'Allow the computer to turn off this device: off'
            }
        } catch { Write-Verbose "Power management not available on $($a.Name): $($_.Exception.Message)" }

        foreach ($cid in $P.NicBindings) {
            $b = Get-NetAdapterBinding -Name $a.Name -ComponentID $cid -ErrorAction SilentlyContinue
            if ($b -and $b.Enabled) {
                if (-not $script:Preview) {
                    Disable-NetAdapterBinding -Name $a.Name -ComponentID $cid -ErrorAction SilentlyContinue
                    [void]$State.NicBindings.Add($id + @{ ComponentID = $cid })
                }
                Write-Ok "binding off: $($b.DisplayName)"
            }
        }

        # NetBIOS over TCP/IP: legacy LAN name broadcasts. Kept on domain PCs.
        $nbt = "HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\Tcpip_$($a.InterfaceGuid)"
        if ((Test-Path $nbt) -and -not $domain -and (Set-CsRegValue $State $nbt 'NetbiosOptions' 'DWord' 2)) { Write-Ok 'NetBIOS over TCP/IP: off' }
    }

    # DSCP marking for CS2. Non-domain PCs ignore QoS policies unless "Do not use NLA" is set.
    [void](Set-CsRegValue $State 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\QoS' 'Do not use NLA' 'String' '1')
    if (-not (Get-NetQosPolicy -Name $script:QosName -ErrorAction SilentlyContinue)) {
        if (-not $script:Preview) {
            try {
                New-NetQosPolicy -Name $script:QosName -AppPathNameMatchCondition 'cs2.exe' -IPProtocolMatchCondition Both -DSCPAction $P.QosDscp -NetworkProfile All -ErrorAction Stop | Out-Null
                [void]$State.QosPolicies.Add($script:QosName)
            } catch { Write-Bad "QoS policy: $($_.Exception.Message.Trim())"; return }
        }
        Write-Ok "QoS: cs2.exe traffic marked DSCP $($P.QosDscp)"
    }
    Write-Host '  Adapter changes apply after a reboot (or after you disable/enable the adapter).' -ForegroundColor DarkGray
}

function Step-CS2($State, $P, $O) {
    Write-Step 'CS2 executable'
    $cs2 = Get-CsCs2Exe
    if ($cs2) {
        [void](Set-CsRegValue $State 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers' $cs2 'String' '~ DISABLEDXMAXIMIZEDWINDOWEDMODE HIGHDPIAWARE')
        [void](Set-CsRegValue $State 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' $cs2 'String' 'GpuPreference=2;')
        Write-Ok "fullscreen optimizations off, high-performance GPU: $cs2"
    } else { Write-Skip 'cs2.exe not found (install CS2 and run this step again)' }

    # Opt-in only: an exclusion on a user-writable folder (Steam libraries are) is a place where
    # malware can hide from Defender. The FPS gain is limited to load times.
    if (-not (Test-CsOption $O 'DefenderExclusion')) {
        Write-Skip 'Defender exclusion: off by default (use -DefenderExclusion, see README "Security")'
        return
    }
    Write-Step 'Defender exclusions (Defender stays on)'
    $paths = @(Get-CsSteamLibraries | ForEach-Object { Join-Path $_ 'steamapps\common\Counter-Strike Global Offensive' } | Where-Object { Test-Path $_ })
    try {
        $pref = Get-MpPreference -ErrorAction Stop
        foreach ($x in $paths) {
            if (@($pref.ExclusionPath) -contains $x) { continue }
            if (-not $script:Preview) { Add-MpPreference -ExclusionPath $x -ErrorAction Stop; [void]$State.Defender.Add(@{ Type = 'Path'; Value = $x }) }
            Write-Ok "exclude $x"
        }
    } catch { Write-Skip "Defender not available (another antivirus?): $($_.Exception.Message.Trim())" }
}

function Step-Apps($State, $P, $O) {
    if (-not (Test-CsOption $O 'KeepOneDrive')) {
        Write-Step 'OneDrive (your files stay in the OneDrive folder)'
        $setup = @("$env:SystemRoot\System32\OneDriveSetup.exe", "$env:SystemRoot\SysWOW64\OneDriveSetup.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
        $present = (Get-Process OneDrive -ErrorAction SilentlyContinue) -or (Test-Path "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe") -or (Test-Path "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe")
        if (-not $present) { Write-Skip 'not installed' }
        elseif ($script:Preview) { Write-Ok 'uninstall OneDrive' }
        else {
            Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force
            if (Get-Command winget -ErrorAction SilentlyContinue) {
                winget uninstall --id Microsoft.OneDrive -e --silent --accept-source-agreements 2>$null | Out-Null
            }
            if ($setup) { Start-Process $setup '/uninstall' -Wait -ErrorAction SilentlyContinue }
            Write-Ok 'OneDrive uninstalled'
        }
    }

    Write-Step 'Bloat apps (not restorable; reinstall from Microsoft Store)'
    # Both cmdlets throw terminating errors without admin rights (preview): fall back to the current user.
    $installed = try { @(Get-AppxPackage -AllUsers -ErrorAction Stop) } catch { @(Get-AppxPackage -ErrorAction SilentlyContinue) }
    $prov = try { @(Get-AppxProvisionedPackage -Online -ErrorAction Stop) } catch { @() }
    foreach ($name in $P.Appx) {
        if ($P.AppxKeep | Where-Object { $name -like $_ }) { continue }
        $pkgs = @($installed | Where-Object Name -eq $name); $pps = @($prov | Where-Object DisplayName -eq $name)
        if (-not ($pkgs.Count + $pps.Count)) { continue }
        if ($script:Preview) { Write-Ok "remove $name"; continue }
        $hit = $false
        foreach ($pkg in $pkgs) {
            try { Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop; $hit = $true }
            catch { try { Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop; $hit = $true } catch { Write-Bad "$name : $($_.Exception.Message.Split("`n")[0])" } }
        }
        foreach ($pp in $pps) {
            try { Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction Stop | Out-Null; $hit = $true }
            catch { Write-Verbose "Provisioned $name : $($_.Exception.Message)" }
        }
        if ($hit) { [void]$State.AppxRemoved.Add($name); Write-Ok "removed $name" }
    }
}

# ---------------------------------------------------------------- run
function Invoke-CsRun {
    <#
      Runs one or more steps with a single backup file, restore point and log.
      Steps: Services, Tweaks, Tasks, Network, CS2, Apps (Apps always runs last: it cannot be undone).
      Options: KeepPrinter, KeepBluetooth, KeepWifi, KeepOneDrive, DefenderExclusion.
      -Preview: read-only; prints what would change and writes nothing.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('Services', 'Tweaks', 'Tasks', 'Network', 'CS2', 'Apps')][string[]]$Steps,
        [hashtable]$Options = @{},
        [switch]$Preview
    )
    $script:Preview = [bool]$Preview
    $script:HwCache = @{}
    if (-not $Preview -and -not (Test-CsAdmin)) { throw 'Administrator rights are required (Preview works without them).' }

    $p = Get-CsProfile
    $ordered = @($script:AllSteps | Where-Object { $Steps -contains $_ })
    if ($Preview) { Write-Host "`n  PREVIEW: nothing will be changed." -ForegroundColor Magenta }

    $other = Get-CsUserMismatch
    if ($other) {
        Write-Bad "Signed-in user is $other, but this runs as $([Environment]::UserDomainName)\$([Environment]::UserName)."
        Write-Bad 'Per-user settings (mouse, Game Bar, startup apps, CS2) go to the admin account. Run it from the gaming account.'
    }

    $state = New-CsState $ordered
    $log = $null
    try {
        if (-not $Preview) {
            Initialize-CsBackupDir
            $log = Join-Path $script:BackupDir ("log-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
            Start-Transcript -Path $log -Force | Out-Null
            Write-Step 'Restore point'
            try {
                Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
                [void](Set-CsRegValue $state 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 'DWord' 0)
                Checkpoint-Computer -Description "CS-FPS-OS: $($ordered -join ', ')" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
                Write-Ok 'Restore point created'
            } catch { Write-Bad "No restore point: $($_.Exception.Message.Trim()). The JSON backup still covers every change." }
        }
        foreach ($s in $ordered) {
            try { & "Step-$s" $state $p $Options }
            finally { Save-CsState $state }   # also when a step fails halfway, so Restore can undo its first half
        }
        Write-Step 'Done'
        if ($Preview) { Write-Host '  Preview finished. Run the same step without Preview to apply it.' -ForegroundColor Magenta }
        else {
            Write-Host "  Backup: $($state.File)"
            Write-Host "  Log:    $log"
            Write-Host '  Reboot, then run Audit to see the process count and FACEIT readiness.' -ForegroundColor Green
        }
    } finally {
        if ($log) { Stop-Transcript | Out-Null }
        $script:Preview = $false
    }
}

# ---------------------------------------------------------------- restore (validated)
function Get-CsRestoreAllowList($P) {
    # Exact values. Being next to an allowed value in the same key is not enough.
    $values = @($P.Registry | ForEach-Object { "$($_.Path)|$($_.Name)" }) + @(
        'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\QoS|Do not use NLA'
        'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore|SystemRestorePointCreationFrequency'
    )
    # Keys whose value names are startup entries or the path of cs2.exe.
    $paths = @(Get-CsRunKeys | ForEach-Object { $_.Approved }) + @(
        'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
        'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
    )
    $services = @($P.Services) + $P.UserServices + @($P.Groups | ForEach-Object { $_.Services; $_.UserServices })
    $tasks = @(Get-CsTaskTargets $P | ForEach-Object { "$($_.TaskPath)|$($_.TaskName)" })
    @{ Values = $values; Paths = $paths; Services = $services; Tasks = $tasks }
}

function Test-CsRestoreRegistry($Entry, $Allow) {
    $nbt = '^HKLM:\\SYSTEM\\CurrentControlSet\\Services\\NetBT\\Parameters\\Interfaces\\Tcpip_\{[0-9A-Fa-f-]{36}\}$'
    ($Allow.Values -contains "$($Entry.Path)|$($Entry.Name)" -or $Allow.Paths -contains $Entry.Path -or
        ($Entry.Path -match $nbt -and $Entry.Name -eq 'NetbiosOptions')) -and
        (-not $Entry.Existed -or $Entry.Kind -in 'String', 'ExpandString', 'Binary', 'DWord', 'QWord', 'MultiString')
}

function Resolve-CsAdapterName($Entry) {
    if ($Entry.PSObject.Properties['Guid'] -and $Entry.Guid) {
        $a = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { "$($_.InterfaceGuid)" -eq $Entry.Guid } | Select-Object -First 1
        if ($a) { return $a.Name }
    }
    $Entry.Adapter
}

function Restore-CsBackup([string]$File, $Allow, $P) {
    $s = Get-Content $File -Raw | ConvertFrom-Json
    Write-Step "Restoring $(Split-Path $File -Leaf) ($($s.Created))"
    $rejected = 0; $failed = 0; $done = 0

    # Reverse order, so a value set twice ends at its first (original) state.
    $reg = @($s.Registry); [array]::Reverse($reg)
    foreach ($r in $reg) {
        if (-not (Test-CsRestoreRegistry $r $Allow)) { $rejected++; Write-Bad "rejected (not a CS-FPS-OS setting): $($r.Path)\$($r.Name)"; continue }
        try {
            if ($r.Existed) {
                $v = $r.Value
                if ($r.Kind -eq 'Binary') { $v = [byte[]]@($v) }
                elseif ($r.Kind -eq 'MultiString') { $v = [string[]]@($v) }
                if (-not (Test-Path $r.Path)) { New-Item -Path $r.Path -Force | Out-Null }
                New-ItemProperty -Path $r.Path -Name $r.Name -PropertyType $r.Kind -Value $v -Force | Out-Null
            } elseif (Test-Path $r.Path) {
                Remove-ItemProperty -Path $r.Path -Name $r.Name -ErrorAction SilentlyContinue
            }
            $done++
        } catch { $failed++; Write-Bad "$($r.Path)\$($r.Name): $($_.Exception.Message.Trim())" }
    }
    Write-Ok "$done registry values"
    $done = 0

    foreach ($v in @($s.Services)) {
        if ($Allow.Services -notcontains $v.Name -or ($null -ne $v.Start -and [int]$v.Start -notin 0..4)) { $rejected++; Write-Bad "rejected service entry: $($v.Name)"; continue }
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$($v.Name)"
        if (-not (Test-Path $key)) { Write-Skip "$($v.Name): service was removed since, nothing to restore"; continue }
        try {
            if ($null -ne $v.Start) { Set-CsServiceStartValue $v.Name ([int]$v.Start) }
            if ($v.UserTemplate) {
                if ($null -ne $v.UserServiceFlags) { Set-ItemProperty $key -Name UserServiceFlags -Value ([int]$v.UserServiceFlags) -Type DWord }
                else { Remove-ItemProperty $key -Name UserServiceFlags -ErrorAction SilentlyContinue }
            }
            $done++
        } catch { $failed++; Write-Bad "$($v.Name): $($_.Exception.Message.Trim())" }
    }
    Write-Ok "$done services"

    foreach ($t in @($s.Tasks)) {
        if ($Allow.Tasks -notcontains "$($t.Path)|$($t.Name)") { $rejected++; Write-Bad "rejected task: $($t.Path)$($t.Name)"; continue }
        Enable-ScheduledTask -TaskPath $t.Path -TaskName $t.Name -ErrorAction SilentlyContinue | Out-Null
    }
    Write-Ok "$(@($s.Tasks).Count) scheduled tasks"

    # Removing an exclusion only ever makes Defender stricter, so no allow-list is needed.
    foreach ($d in @($s.Defender)) {
        if ($d.Type -eq 'Path') { Remove-MpPreference -ExclusionPath $d.Value -ErrorAction SilentlyContinue }
        else { Remove-MpPreference -ExclusionProcess $d.Value -ErrorAction SilentlyContinue }
    }

    if ($s.PSObject.Properties['NicProps']) {
        $np = @($s.NicProps); [array]::Reverse($np)
        foreach ($n in $np) {
            if ($P.NicProperties.Keys -notcontains $n.Keyword -or "$($n.Value)" -notmatch '^-?\d{1,6}$') { $rejected++; continue }
            Set-NetAdapterAdvancedProperty -Name (Resolve-CsAdapterName $n) -RegistryKeyword $n.Keyword -RegistryValue "$($n.Value)" -NoRestart -ErrorAction SilentlyContinue
        }
        foreach ($n in @($s.NicPower)) { Set-NetAdapterPowerManagement -Name (Resolve-CsAdapterName $n) -AllowComputerToTurnOffDevice Enabled -NoRestart -ErrorAction SilentlyContinue }
        foreach ($n in @($s.NicBindings)) {
            if ($P.NicBindings -notcontains $n.ComponentID) { $rejected++; continue }
            Enable-NetAdapterBinding -Name (Resolve-CsAdapterName $n) -ComponentID $n.ComponentID -ErrorAction SilentlyContinue
        }
        foreach ($q in @($s.QosPolicies)) { if ($q -eq $script:QosName) { Remove-NetQosPolicy -Name $q -Confirm:$false -ErrorAction SilentlyContinue } }
        Write-Ok "$(@($s.NicProps).Count + @($s.NicPower).Count + @($s.NicBindings).Count + @($s.QosPolicies).Count) network settings"
    }

    if ($s.PSObject.Properties['Features'] -and @($s.Features) -contains 'Recall') {
        try { Enable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction Stop | Out-Null; Write-Ok 'Recall feature back' }
        catch { $failed++; Write-Bad "Recall: $($_.Exception.Message.Trim())" }
    }

    if (@($s.AppxRemoved).Count) {
        Write-Bad ('Removed apps are not restored. Reinstall the ones you want from Microsoft Store: ' + (@($s.AppxRemoved) -join ', '))
    }
    if ($rejected) { Write-Bad "$rejected entries were rejected. The backup may have been edited." }
    $script:RestoreFailed = $failed
}

function Invoke-CsRestore {
    <# Undoes every CS-FPS-OS run, newest first, then moves the backups to .\restored. #>
    [CmdletBinding()]
    param([string]$BackupFile)
    if (-not (Test-CsAdmin)) { throw 'Administrator rights are required.' }
    if (-not (Test-Path $script:BackupDir)) { Write-Skip "Nothing to restore (no $script:BackupDir)"; return }
    Initialize-CsBackupDir
    # @() must wrap the whole "if": it unrolls a single file, and .Count on that throws in strict mode.
    $files = @(if ($BackupFile) { Get-Item $BackupFile }
               else { Get-ChildItem $script:BackupDir -Filter 'backup-*.json' -ErrorAction SilentlyContinue | Sort-Object Name -Descending })
    if (-not $files.Count) { Write-Skip "Nothing to restore (no backups in $script:BackupDir)"; return }
    $p = Get-CsProfile
    $allow = Get-CsRestoreAllowList $p
    $done = Join-Path $script:BackupDir 'restored'
    if (-not (Test-Path $done)) { New-Item -ItemType Directory -Path $done | Out-Null }
    $n = 0
    foreach ($f in $files) {
        if (-not (Test-CsTrustedFile $f.FullName)) { Write-Bad "Skipped $($f.Name): not owned by Administrators or SYSTEM"; continue }
        Restore-CsBackup $f.FullName $allow $p
        if ($script:RestoreFailed) { Write-Bad "$($script:RestoreFailed) entries of $($f.Name) failed. The backup stays in place: run Restore again after a reboot."; continue }
        Move-Item $f.FullName $done -Force
        $n++
    }
    Write-Host "`n  Restored $n run(s). Reboot to finish." -ForegroundColor Green
}

# ---------------------------------------------------------------- audit (read-only)
function Get-CsAudit {
    [CmdletBinding()] param()
    $script:HwCache = @{}
    $os = Get-CimInstance Win32_OperatingSystem
    $procs = @(Get-Process)
    $usedGB = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 2)
    $totalGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)

    Write-Step 'System'
    Write-Host ("  Processes: {0}   svchost: {1}   running services: {2}" -f $procs.Count,
        @($procs | Where-Object Name -eq 'svchost').Count, @(Get-Service | Where-Object Status -eq 'Running').Count)
    Write-Host "  RAM in use: $usedGB GB of $totalGB GB"
    Write-Host '  Largest processes:'
    $procs | Sort-Object WorkingSet64 -Descending | Select-Object -First 12 | ForEach-Object {
        Write-Host ("    {0,-32} {1,7:N0} MB" -f $_.Name, ($_.WorkingSet64 / 1MB))
    }
    $other = Get-CsUserMismatch
    if ($other) { Write-Bad "Signed-in user is $other; this window runs as another account (per-user settings would go there)." }

    Write-Step 'Hardware detected (decides which service groups stay on)'
    foreach ($k in 'Printer', 'Bluetooth', 'Wifi', 'Laptop', 'Touch', 'XboxPad', 'Hdd', 'Domain') {
        Write-Host ("  {0,-10} {1}" -f $k, $(if (Test-CsHardware $k) { 'yes' } else { 'no' }))
    }

    Write-Step 'Network adapters'
    $keys = @((Get-CsProfile).NicProperties.Keys)
    foreach ($a in Get-CsPhysicalAdapters) {
        Write-Host ("  {0} - {1} [{2}, {3}]" -f $a.Name, $a.InterfaceDescription, $a.Status, $a.LinkSpeed)
        foreach ($pr in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue | Where-Object { $keys -contains $_.RegistryKeyword })) {
            Write-Host ("    {0,-38} {1}" -f $pr.DisplayName, $pr.DisplayValue) -ForegroundColor DarkGray
        }
    }

    Write-Step 'FACEIT readiness'
    $ok = $true
    $cv = Get-Item 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$cv.GetValue('CurrentBuildNumber')
    if ($build -ge 22000) { Write-Host "  [+] Windows 11 build $build.$($cv.GetValue('UBR')) ($($cv.GetValue('DisplayVersion')))" -ForegroundColor Green }
    else { Write-Bad "Windows build ${build}: FACEIT requires Windows 11"; $ok = $false }
    $branch = Get-CsRegValue 'HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\UI\Selection' 'UIBranch'
    if ($branch) { Write-Bad "Enrolled in Windows Insider '$branch': FACEIT does not support Insider builds"; $ok = $false }
    if (-not (Test-CsAdmin)) { Write-Skip 'Not elevated: Secure Boot, TPM and bcdedit checks need administrator rights' }
    else {
        try { if (Confirm-SecureBootUEFI -ErrorAction Stop) { Write-Host '  [+] Secure Boot on' -ForegroundColor Green } else { Write-Bad 'Secure Boot off'; $ok = $false } }
        catch { Write-Bad 'Secure Boot unsupported (Legacy/CSM boot?)'; $ok = $false }
        try {
            $tpm = Get-Tpm -ErrorAction Stop
            if ($tpm.TpmPresent -and $tpm.TpmReady) { Write-Host '  [+] TPM 2.0 ready' -ForegroundColor Green } else { Write-Bad 'TPM not ready'; $ok = $false }
        } catch { Write-Bad 'TPM state unknown' }
        $bcd = (bcdedit /enum '{current}' 2>$null) -join "`n"
        foreach ($flag in 'testsigning', 'nointegritychecks', 'debug') {
            $m = [regex]::Match($bcd, "(?im)^$flag\s+(\S+)")
            if ($m.Success -and -not (Test-CsMatch $m.Groups[1].Value '^(No|Hay|Off|Nein|Non|Nee|Nie)')) { Write-Bad "bcdedit $flag is on: FACEIT will refuse to start"; $ok = $false }
        }
        $nx = [regex]::Match($bcd, '(?im)^nx\s+(\S+)')
        if ($nx.Success -and (Test-CsMatch $nx.Groups[1].Value 'AlwaysOff')) { Write-Bad 'DEP (nx) AlwaysOff: FACEIT will refuse'; $ok = $false }
        $hv = [regex]::Match($bcd, '(?im)^hypervisorlaunchtype\s+(\S+)')
        if ($hv.Success -and (Test-CsMatch $hv.Groups[1].Value '^Off')) { Write-Bad 'hypervisorlaunchtype Off: VBS cannot run'; $ok = $false }
    }
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
    if ($dg) {
        if ($dg.VirtualizationBasedSecurityStatus -eq 2) { Write-Host '  [+] VBS running' -ForegroundColor Green } else { Write-Bad 'VBS not running (needed at higher Elo)' }
        if (@($dg.SecurityServicesRunning) -contains 2) { Write-Host '  [+] Memory Integrity (HVCI) on' -ForegroundColor Green } else { Write-Bad 'Memory Integrity off (FACEIT may ask for it)' }
    }
    foreach ($svc in 'FACEIT', 'wuauserv', 'CryptSvc', 'W32Time', 'Winmgmt', 'BFE') {
        $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
        if (-not $s) { if ($svc -eq 'FACEIT') { Write-Skip 'FACEIT AC not installed' }; continue }
        if ($s.StartType -eq 'Disabled') { Write-Bad "$svc is Disabled: set it back to Manual"; $ok = $false } else { Write-Host "  [+] $svc $($s.StartType)" -ForegroundColor Green }
    }
    if ($ok) { Write-Host "`n  FACEIT checks passed." -ForegroundColor Green } else { Write-Host "`n  Fix the items marked [!] before queueing on FACEIT." -ForegroundColor Yellow }
}

Export-ModuleMember -Function Get-CsProfile, Test-CsAdmin, Test-CsHardware, Invoke-CsRun, Invoke-CsRestore, Get-CsAudit, Get-CsCs2Exe, Get-CsSteamLibraries
