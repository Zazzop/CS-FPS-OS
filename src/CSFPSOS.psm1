#requires -Version 5.1
# CS-FPS-OS engine. Each step records what it changes in a JSON backup before moving on,
# so Invoke-CsRestore can put it back. AppX removal is the only change that is not undone.
# Power plans are deliberately never touched.

Set-StrictMode -Version 2
$script:BackupDir = Join-Path $env:ProgramData 'CS-FPS-OS'
$script:AllSteps  = @('Services', 'Tweaks', 'Tasks', 'Network', 'CS2', 'Apps')

function Get-CsProfile { Import-PowerShellDataFile (Join-Path $PSScriptRoot 'profile.psd1') }

function Write-Step([string]$Text) { Write-Host "`n== $Text" -ForegroundColor Cyan }
function Write-Ok([string]$Text)   { Write-Host "  [+] $Text" -ForegroundColor Green }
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

# ---------------------------------------------------------------- backup state
function New-CsState([string[]]$Steps) {
    if (-not (Test-Path $script:BackupDir)) { New-Item -ItemType Directory -Path $script:BackupDir | Out-Null }
    [pscustomobject]@{
        File        = Join-Path $script:BackupDir ("backup-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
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
        AppxRemoved = New-Object System.Collections.ArrayList
    }
}

function Save-CsState($State) { $State | ConvertTo-Json -Depth 6 | Set-Content -Path $State.File -Encoding UTF8 }

# ---------------------------------------------------------------- primitives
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
    } else {
        New-Item -Path $Path -Force | Out-Null
    }
    if ($Kind -eq 'Binary') { $Value = [byte[]]$Value }
    if ($Kind -eq 'DWord' -and $Value -is [long]) { $Value = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$Value), 0) }
    New-ItemProperty -Path $Path -Name $Name -PropertyType $Kind -Value $Value -Force | Out-Null
    if ($State) {
        [void]$State.Registry.Add([pscustomobject]@{ Path = $Path; Name = $Name; Existed = $existed; Kind = $oldKind; Value = $old })
    }
}

function Set-CsServiceStart {
    param($State, [string]$Name, [int]$Start = 4, [switch]$UserTemplate)
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    if (-not (Test-Path $key)) { return $false }
    $oldStart = Get-CsRegValue $key 'Start'
    $oldFlags = Get-CsRegValue $key 'UserServiceFlags'
    if ($oldStart -eq $Start -and (-not $UserTemplate -or $oldFlags -eq 0)) { return $false }
    try {
        Set-ItemProperty -Path $key -Name Start -Value $Start -Type DWord -ErrorAction Stop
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

# ---------------------------------------------------------------- hardware detection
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

function Test-CsLaptop { [bool](Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) }

function Test-CsTouch {
    if (-not ('CsFpsOs.User32' -as [type])) {
        Add-Type -Namespace CsFpsOs -Name User32 -MemberDefinition '[DllImport("user32.dll")] public static extern int GetSystemMetrics(int nIndex);'
    }
    ([CsFpsOs.User32]::GetSystemMetrics(94) -band 0xCF) -ne 0   # SM_DIGITIZER: touch / pen present
}

function Test-CsHardware([string]$Kind) {
    switch ($Kind) {
        'Printer'   { [bool](Get-Printer -ErrorAction SilentlyContinue | Where-Object { -not (Test-CsMatch $_.Name 'PDF|XPS|OneNote|Fax') }) }
        'Bluetooth' { [bool](Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match '^(BTHENUM|BTHLE|BTHLEDEVICE)\\' }) }
        'Wifi'      { (Test-CsLaptop) -or [bool](Get-CsPhysicalAdapters | Where-Object { $_.Status -eq 'Up' -and (Test-CsWireless $_) }) }
        'Laptop'    { Test-CsLaptop }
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
}

# ---------------------------------------------------------------- steps
function Step-Services($State, $P, $O) {
    Write-Step 'Services'
    $svc = @($P.Services); $user = @($P.UserServices)
    foreach ($g in $P.Groups) {
        $forced = $O.ContainsKey("Keep$($g.Detect)") -and $O["Keep$($g.Detect)"]
        if ($forced -or (Test-CsHardware $g.Detect)) { Write-Skip "$($g.Name): needed on this PC, kept"; continue }
        $svc += $g.Services; $user += $g.UserServices
        Write-Ok "$($g.Name): not needed, disabled"
    }
    $n = 0
    foreach ($s in $svc)  { if ($P.Protected -notcontains $s -and (Set-CsServiceStart $State $s 4)) { $n++ } }
    foreach ($s in $user) { if ($P.Protected -notcontains $s -and (Set-CsServiceStart $State $s 4 -UserTemplate)) { $n++ } }
    Write-Ok "$n services disabled (active after reboot)"
}

function Step-Tweaks($State, $P, $O) {
    Write-Step 'System tweaks: telemetry, svchost grouping, Search, Widgets, Copilot, Game Bar, mouse, visuals'
    foreach ($r in $P.Registry) { Set-CsRegValue $State $r.Path $r.Name $r.Kind $r.Value }
    Write-Ok "$(@($P.Registry).Count) values set"
    $feat = Get-WindowsOptionalFeature -Online -FeatureName 'Recall' -ErrorAction SilentlyContinue
    if ($feat -and $feat.State -eq 'Enabled') { Disable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction SilentlyContinue | Out-Null; Write-Ok 'Recall off' }
}

function Step-Tasks($State, $P, $O) {
    Write-Step 'Scheduled tasks'
    $t = 0
    $all = @(Get-ScheduledTask -ErrorAction SilentlyContinue)
    $targets = foreach ($full in $P.Tasks) {
        $i = $full.LastIndexOf('\')
        $all | Where-Object { $_.TaskPath -eq $full.Substring(0, $i + 1) -and $_.TaskName -eq $full.Substring($i + 1) }
    }
    $targets = @($targets) + @($all | Where-Object { $tn = $_.TaskName; $_.TaskPath -eq '\' -and @($P.TaskPatterns | Where-Object { $tn -like $_ }).Count })
    foreach ($task in $targets) {
        if ($task.State -eq 'Disabled') { continue }
        try {
            Disable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
            [void]$State.Tasks.Add(@{ Path = $task.TaskPath; Name = $task.TaskName }); $t++
        } catch { Write-Bad "$($task.TaskPath)$($task.TaskName): $($_.Exception.Message.Trim())" }
    }
    Write-Ok "$t tasks disabled"

    Write-Step 'Startup apps (kept: Steam, FACEIT, Discord, TeamSpeak, GPU / audio / peripheral software)'
    $runs = @(
        @{ Run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run' }
        @{ Run = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run' }
        @{ Run = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Approved = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32' }
    )
    $off = [byte[]](3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    foreach ($r in $runs) {
        if (-not (Test-Path $r.Run)) { continue }
        $key = Get-Item $r.Run
        foreach ($name in $key.GetValueNames()) {
            if (-not $name) { continue }
            if (Test-CsMatch "$name $($key.GetValue($name))" $P.StartupKeep) { Write-Skip "kept: $name"; continue }
            Set-CsRegValue $State $r.Approved $name 'Binary' $off
            Write-Ok "off: $name"
        }
    }
}

function Step-Network($State, $P, $O) {
    Write-Step 'Network adapters'
    $adapters = Get-CsPhysicalAdapters
    if (-not $adapters) { Write-Skip 'No physical network adapter found'; return }
    foreach ($a in $adapters) {
        $kind = if (Test-CsWireless $a) { 'wireless' } else { 'wired' }
        Write-Host "  $($a.Name) - $($a.InterfaceDescription) ($kind)" -ForegroundColor White

        # Advanced properties by keyword: only when present and the value is accepted.
        foreach ($kw in $P.NicProperties.Keys) {
            $prop = Get-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword $kw -ErrorAction SilentlyContinue
            if (-not $prop) { continue }
            $want = [string]$P.NicProperties[$kw]
            $cur  = [string](@($prop.RegistryValue)[0])
            if ($cur -eq $want) { continue }
            $valid = @($prop.ValidRegistryValues)
            if ($valid.Count -and $valid -notcontains $want) { continue }
            try {
                Set-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword $kw -RegistryValue $want -NoRestart -ErrorAction Stop
                [void]$State.NicProps.Add(@{ Adapter = $a.Name; Keyword = $kw; Value = $cur })
                Write-Ok "$($prop.DisplayName): $($prop.DisplayValue) -> $want"
            } catch { Write-Bad "$kw : $($_.Exception.Message.Trim())" }
        }

        # Windows may switch the adapter off to save power.
        try {
            $pm = Get-NetAdapterPowerManagement -Name $a.Name -ErrorAction Stop
            if ("$($pm.AllowComputerToTurnOffDevice)" -eq 'Enabled') {
                Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice Disabled -NoRestart -ErrorAction Stop
                [void]$State.NicPower.Add(@{ Adapter = $a.Name; Value = 'Enabled' })
                Write-Ok 'Allow the computer to turn off this device: off'
            }
        } catch { }

        foreach ($id in $P.NicBindings) {
            $b = Get-NetAdapterBinding -Name $a.Name -ComponentID $id -ErrorAction SilentlyContinue
            if ($b -and $b.Enabled) {
                Disable-NetAdapterBinding -Name $a.Name -ComponentID $id -ErrorAction SilentlyContinue
                [void]$State.NicBindings.Add(@{ Adapter = $a.Name; ComponentID = $id })
                Write-Ok "binding off: $($b.DisplayName)"
            }
        }

        # NetBIOS over TCP/IP: legacy LAN name broadcasts. Kept on domain PCs.
        $nbt = "HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\Tcpip_$($a.InterfaceGuid)"
        if ((Test-Path $nbt) -and -not (Test-CsHardware 'Domain') -and (Get-CsRegValue $nbt 'NetbiosOptions') -ne 2) {
            Set-CsRegValue $State $nbt 'NetbiosOptions' 'DWord' 2
            Write-Ok 'NetBIOS over TCP/IP: off'
        }
    }

    # DSCP marking for CS2. Non-domain PCs ignore QoS policies unless "Do not use NLA" is set.
    Set-CsRegValue $State 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\QoS' 'Do not use NLA' 'String' '1'
    $qos = 'CS-FPS-OS CS2'
    if (-not (Get-NetQosPolicy -Name $qos -ErrorAction SilentlyContinue)) {
        try {
            New-NetQosPolicy -Name $qos -AppPathNameMatchCondition 'cs2.exe' -IPProtocolMatchCondition Both -DSCPAction $P.QosDscp -NetworkProfile All -ErrorAction Stop | Out-Null
            [void]$State.QosPolicies.Add($qos)
            Write-Ok "QoS: cs2.exe traffic marked DSCP $($P.QosDscp)"
        } catch { Write-Bad "QoS policy: $($_.Exception.Message.Trim())" }
    }
    Write-Host '  Adapter changes apply after a reboot (or after you disable/enable the adapter).' -ForegroundColor DarkGray
}

function Step-CS2($State, $P, $O) {
    Write-Step 'CS2 executable'
    $cs2 = Get-CsCs2Exe
    if ($cs2) {
        Set-CsRegValue $State 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers' $cs2 'String' '~ DISABLEDXMAXIMIZEDWINDOWEDMODE HIGHDPIAWARE'
        Set-CsRegValue $State 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' $cs2 'String' 'GpuPreference=2;'
        Write-Ok "Fullscreen optimizations off, high-performance GPU: $cs2"
    } else { Write-Skip 'cs2.exe not found (install CS2 and run this step again)' }

    Write-Step 'Defender exclusions (Defender stays on)'
    $paths = @(Get-CsSteamLibraries | ForEach-Object { Join-Path $_ 'steamapps\common\Counter-Strike Global Offensive' } | Where-Object { Test-Path $_ })
    try {
        $pref = Get-MpPreference -ErrorAction Stop
        foreach ($x in $paths) {
            if (@($pref.ExclusionPath) -notcontains $x) { Add-MpPreference -ExclusionPath $x -ErrorAction Stop; [void]$State.Defender.Add(@{ Type = 'Path'; Value = $x }); Write-Ok $x }
        }
        if (@($pref.ExclusionProcess) -notcontains 'cs2.exe') { Add-MpPreference -ExclusionProcess 'cs2.exe' -ErrorAction Stop; [void]$State.Defender.Add(@{ Type = 'Process'; Value = 'cs2.exe' }); Write-Ok 'cs2.exe' }
    } catch { Write-Skip "Defender not available (another antivirus?): $($_.Exception.Message.Trim())" }
}

function Step-Apps($State, $P, $O) {
    if (-not ($O.ContainsKey('KeepOneDrive') -and $O.KeepOneDrive)) {
        Write-Step 'OneDrive (your files stay in the OneDrive folder)'
        Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            winget uninstall --id Microsoft.OneDrive -e --silent --accept-source-agreements 2>$null | Out-Null
        }
        $setup = @("$env:SystemRoot\System32\OneDriveSetup.exe", "$env:SystemRoot\SysWOW64\OneDriveSetup.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
        if ($setup) { Start-Process $setup '/uninstall' -Wait -ErrorAction SilentlyContinue }
        Write-Ok 'OneDrive uninstalled'
    }

    Write-Step 'Bloat apps (not restorable; reinstall from Microsoft Store)'
    $installed = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)
    $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
    foreach ($name in $P.Appx) {
        if ($P.AppxKeep | Where-Object { $name -like $_ }) { continue }
        $hit = $false
        foreach ($pkg in ($installed | Where-Object Name -eq $name)) {
            try { Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop; $hit = $true }
            catch { try { Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop; $hit = $true } catch { Write-Bad "$name : $($_.Exception.Message.Split("`n")[0])" } }
        }
        foreach ($pp in ($prov | Where-Object DisplayName -eq $name)) {
            try { Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction Stop | Out-Null; $hit = $true } catch { }
        }
        if ($hit) { [void]$State.AppxRemoved.Add($name); Write-Ok $name }
    }
}

# ---------------------------------------------------------------- run
function Invoke-CsRun {
    <#
      Runs one or more steps with a single backup file and restore point.
      Steps: Services, Tweaks, Tasks, Network, CS2, Apps (Apps always runs last: it cannot be undone).
      Options: KeepPrinter, KeepBluetooth, KeepWifi, KeepOneDrive.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateSet('Services', 'Tweaks', 'Tasks', 'Network', 'CS2', 'Apps')][string[]]$Steps, [hashtable]$Options = @{})

    $p = Get-CsProfile
    $ordered = $script:AllSteps | Where-Object { $Steps -contains $_ }
    $state = New-CsState $ordered

    Write-Step 'Restore point'
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
        Set-CsRegValue $state 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 'DWord' 0
        Checkpoint-Computer -Description "CS-FPS-OS: $($ordered -join ', ')" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        Write-Ok 'Restore point created'
    } catch { Write-Bad "No restore point: $($_.Exception.Message.Trim()). The JSON backup still covers every change." }

    foreach ($s in $ordered) {
        & "Step-$s" $state $p $Options
        Save-CsState $state      # after every step, so a crash never loses the record
    }

    Write-Step 'Done'
    Write-Host "  Backup: $($state.File)"
    Write-Host '  Reboot, then run Audit to see the process count and FACEIT readiness.' -ForegroundColor Green
}

# ---------------------------------------------------------------- restore
function Restore-CsBackup([string]$File) {
    $s = Get-Content $File -Raw | ConvertFrom-Json
    Write-Step "Restoring $(Split-Path $File -Leaf) ($($s.Created))"

    # Reverse order, so a value set twice ends at its first (original) state.
    $reg = @($s.Registry); [array]::Reverse($reg)
    foreach ($r in $reg) {
        try {
            if ($r.Existed) {
                $v = $r.Value
                if ($r.Kind -eq 'Binary') { $v = [byte[]]@($v) }
                elseif ($r.Kind -eq 'MultiString') { $v = [string[]]@($v) }
                New-ItemProperty -Path $r.Path -Name $r.Name -PropertyType $r.Kind -Value $v -Force | Out-Null
            } elseif (Test-Path $r.Path) {
                Remove-ItemProperty -Path $r.Path -Name $r.Name -ErrorAction SilentlyContinue
            }
        } catch { Write-Bad "$($r.Path)\$($r.Name): $($_.Exception.Message.Trim())" }
    }
    Write-Ok "$(@($s.Registry).Count) registry values"

    foreach ($v in @($s.Services)) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$($v.Name)"
        try {
            if ($null -ne $v.Start) { Set-ItemProperty $key -Name Start -Value $v.Start -Type DWord -ErrorAction Stop }
            if ($v.UserTemplate) {
                if ($null -ne $v.UserServiceFlags) { Set-ItemProperty $key -Name UserServiceFlags -Value $v.UserServiceFlags -Type DWord }
                else { Remove-ItemProperty $key -Name UserServiceFlags -ErrorAction SilentlyContinue }
            }
        } catch { Write-Bad "$($v.Name): $($_.Exception.Message.Trim())" }
    }
    Write-Ok "$(@($s.Services).Count) services"

    foreach ($t in @($s.Tasks)) { Enable-ScheduledTask -TaskPath $t.Path -TaskName $t.Name -ErrorAction SilentlyContinue | Out-Null }
    Write-Ok "$(@($s.Tasks).Count) scheduled tasks"

    foreach ($d in @($s.Defender)) {
        if ($d.Type -eq 'Path') { Remove-MpPreference -ExclusionPath $d.Value -ErrorAction SilentlyContinue }
        else { Remove-MpPreference -ExclusionProcess $d.Value -ErrorAction SilentlyContinue }
    }

    if ($s.PSObject.Properties['NicProps']) {
        $np = @($s.NicProps); [array]::Reverse($np)
        foreach ($n in $np) { Set-NetAdapterAdvancedProperty -Name $n.Adapter -RegistryKeyword $n.Keyword -RegistryValue $n.Value -NoRestart -ErrorAction SilentlyContinue }
        foreach ($n in @($s.NicPower)) { Set-NetAdapterPowerManagement -Name $n.Adapter -AllowComputerToTurnOffDevice $n.Value -NoRestart -ErrorAction SilentlyContinue }
        foreach ($n in @($s.NicBindings)) { Enable-NetAdapterBinding -Name $n.Adapter -ComponentID $n.ComponentID -ErrorAction SilentlyContinue }
        foreach ($q in @($s.QosPolicies)) { Remove-NetQosPolicy -Name $q -Confirm:$false -ErrorAction SilentlyContinue }
        Write-Ok "$(@($s.NicProps).Count + @($s.NicPower).Count + @($s.NicBindings).Count + @($s.QosPolicies).Count) network settings"
    }

    if (@($s.AppxRemoved).Count) {
        Write-Bad ('Removed apps are not restored. Reinstall the ones you want from Microsoft Store: ' + (@($s.AppxRemoved) -join ', '))
    }
}

function Invoke-CsRestore {
    <# Undoes every CS-FPS-OS run, newest first, then moves the backups to .\restored. #>
    [CmdletBinding()]
    param([string]$BackupFile)
    $files = if ($BackupFile) { @(Get-Item $BackupFile) }
             else { @(Get-ChildItem $script:BackupDir -Filter 'backup-*.json' -ErrorAction SilentlyContinue | Sort-Object Name -Descending) }
    if (-not $files.Count) { Write-Skip "Nothing to restore (no backups in $script:BackupDir)"; return }
    $done = Join-Path (Split-Path $files[0].FullName) 'restored'
    if (-not (Test-Path $done)) { New-Item -ItemType Directory -Path $done | Out-Null }
    foreach ($f in $files) {
        Restore-CsBackup $f.FullName
        Move-Item $f.FullName $done -Force
    }
    Write-Host "`n  Restored $($files.Count) run(s). Reboot to finish." -ForegroundColor Green
}

# ---------------------------------------------------------------- audit (read-only)
function Get-CsAudit {
    [CmdletBinding()] param()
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
    if ($build -ge 22000) { Write-Ok "Windows 11 build $build.$($cv.GetValue('UBR')) ($($cv.GetValue('DisplayVersion')))" }
    else { Write-Bad "Windows build ${build}: FACEIT requires Windows 11"; $ok = $false }
    $branch = Get-CsRegValue 'HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\UI\Selection' 'UIBranch'
    if ($branch) { Write-Bad "Enrolled in Windows Insider '$branch': FACEIT does not support Insider builds"; $ok = $false }
    if (-not (Test-CsAdmin)) { Write-Skip 'Not elevated: Secure Boot, TPM and bcdedit checks need administrator rights' }
    else {
        try { if (Confirm-SecureBootUEFI -ErrorAction Stop) { Write-Ok 'Secure Boot on' } else { Write-Bad 'Secure Boot off'; $ok = $false } }
        catch { Write-Bad 'Secure Boot unsupported (Legacy/CSM boot?)'; $ok = $false }
        try {
            $tpm = Get-Tpm -ErrorAction Stop
            if ($tpm.TpmPresent -and $tpm.TpmReady) { Write-Ok 'TPM 2.0 ready' } else { Write-Bad 'TPM not ready'; $ok = $false }
        } catch { Write-Bad 'TPM state unknown' }
        $bcd = (bcdedit /enum '{current}' 2>$null) -join "`n"
        foreach ($flag in 'testsigning', 'nointegritychecks', 'debug') {
            $m = [regex]::Match($bcd, "(?im)^$flag\s+(\S+)")
            if ($m.Success -and $m.Groups[1].Value -notmatch '^(No|Hay|Off|Nein|Non|Nee|Nie)') { Write-Bad "bcdedit $flag is on: FACEIT will refuse to start"; $ok = $false }
        }
        $nx = [regex]::Match($bcd, '(?im)^nx\s+(\S+)')
        if ($nx.Success -and $nx.Groups[1].Value -match 'AlwaysOff') { Write-Bad 'DEP (nx) AlwaysOff: FACEIT will refuse'; $ok = $false }
        $hv = [regex]::Match($bcd, '(?im)^hypervisorlaunchtype\s+(\S+)')
        if ($hv.Success -and $hv.Groups[1].Value -match 'Off') { Write-Bad 'hypervisorlaunchtype Off: VBS cannot run'; $ok = $false }
    }
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
    if ($dg) {
        if ($dg.VirtualizationBasedSecurityStatus -eq 2) { Write-Ok 'VBS running' } else { Write-Bad 'VBS not running (needed at higher Elo)' }
        if (@($dg.SecurityServicesRunning) -contains 2) { Write-Ok 'Memory Integrity (HVCI) on' } else { Write-Bad 'Memory Integrity off (FACEIT may ask for it)' }
    }
    foreach ($svc in 'FACEIT', 'wuauserv', 'CryptSvc', 'W32Time', 'Winmgmt', 'BFE') {
        $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
        if (-not $s) { if ($svc -eq 'FACEIT') { Write-Skip 'FACEIT AC not installed' }; continue }
        if ($s.StartType -eq 'Disabled') { Write-Bad "$svc is Disabled: set it back to Manual"; $ok = $false } else { Write-Ok "$svc $($s.StartType)" }
    }
    if ($ok) { Write-Host "`n  FACEIT checks passed." -ForegroundColor Green } else { Write-Host "`n  Fix the items marked [!] before queueing on FACEIT." -ForegroundColor Yellow }
}

Export-ModuleMember -Function Get-CsProfile, Test-CsAdmin, Test-CsHardware, Invoke-CsRun, Invoke-CsRestore, Get-CsAudit, Get-CsCs2Exe, Get-CsSteamLibraries
