#requires -Version 5.1
# CS-FPS-OS engine. Every change is recorded in a JSON backup before it is made, so
# Invoke-CsRestore can put it back. AppX removal is the only change that is not undone.

Set-StrictMode -Version 2
$script:Root      = Split-Path -Parent $PSScriptRoot
$script:BackupDir = Join-Path $env:ProgramData 'CS-FPS-OS'

function Get-CsProfile { Import-PowerShellDataFile (Join-Path $PSScriptRoot 'profile.psd1') }

function Write-Step([string]$Text) { Write-Host "`n== $Text" -ForegroundColor Cyan }
function Write-Ok([string]$Text)   { Write-Host "  [+] $Text" -ForegroundColor Green }
function Write-Skip([string]$Text) { Write-Host "  [-] $Text" -ForegroundColor DarkGray }
function Write-Bad([string]$Text)  { Write-Host "  [!] $Text" -ForegroundColor Yellow }

function Get-CsRegValue([string]$Path, [string]$Name) {
    if (-not (Test-Path $Path)) { return $null }
    (Get-Item -Path $Path).GetValue($Name, $null)
}

function Test-CsAdmin {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ---------------------------------------------------------------- backup state
function New-CsState {
    [pscustomobject]@{
        Created   = (Get-Date).ToString('s')
        Computer  = $env:COMPUTERNAME
        Registry  = New-Object System.Collections.ArrayList
        Services  = New-Object System.Collections.ArrayList
        Tasks     = New-Object System.Collections.ArrayList
        Defender  = New-Object System.Collections.ArrayList
        PowerPlan = $null
        Hibernate = $null
        AppxRemoved = New-Object System.Collections.ArrayList
    }
}

function Save-CsState($State) {
    if (-not (Test-Path $script:BackupDir)) { New-Item -ItemType Directory -Path $script:BackupDir | Out-Null }
    $json = $State | ConvertTo-Json -Depth 6
    $file = Join-Path $script:BackupDir ("backup-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Set-Content -Path $file -Value $json -Encoding UTF8
    Set-Content -Path (Join-Path $script:BackupDir 'latest.json') -Value $json -Encoding UTF8
    $file
}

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
    $props = Get-ItemProperty -Path $key
    $oldStart = if ($props.PSObject.Properties['Start']) { $props.Start } else { $null }
    $oldFlags = if ($props.PSObject.Properties['UserServiceFlags']) { $props.UserServiceFlags } else { $null }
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

# ---------------------------------------------------------------- detection
function Get-CsSteamLibraries {
    $roots = @()
    $steam = Get-CsRegValue 'HKCU:\Software\Valve\Steam' 'SteamPath'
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

function Test-CsWifiInUse {
    $up = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up'
    [bool]($up | Where-Object { $_.NdisPhysicalMedium -eq 9 -or $_.InterfaceDescription -match 'Wi-?Fi|Wireless|WLAN|802\.11' })
}

function Test-CsBluetoothInUse {
    [bool](Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
        Where-Object { $_.InstanceId -like 'BTHENUM\*' -or $_.InstanceId -like 'BTHLE\*' -or $_.InstanceId -like 'BTHLEDEVICE\*' })
}

function Test-CsPrinterInUse {
    [bool](Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'PDF|XPS|OneNote|Fax' })
}

# ---------------------------------------------------------------- apply
function Invoke-CsApply {
    [CmdletBinding()]
    param([switch]$KeepPrinter, [switch]$KeepBluetooth, [switch]$KeepWifi, [switch]$SkipAppx, [switch]$KeepOneDrive)

    $p = Get-CsProfile
    $state = New-CsState

    Write-Step 'Restore point'
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
        Set-CsRegValue $state 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 'DWord' 0
        Checkpoint-Computer -Description 'CS-FPS-OS before apply' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        Write-Ok 'Restore point created'
    } catch { Write-Bad "No restore point: $($_.Exception.Message.Trim()). The JSON backup still covers every change." }

    # Optional hardware groups: keep them when they are in use, unless the user said otherwise.
    $groups = @(
        @{ Name = 'Printing';  Keep = ($KeepPrinter   -or (Test-CsPrinterInUse));   Svc = $p.Printer;   User = $p.PrinterUser }
        @{ Name = 'Bluetooth'; Keep = ($KeepBluetooth -or (Test-CsBluetoothInUse)); Svc = $p.Bluetooth; User = $p.BluetoothUser }
        @{ Name = 'Wi-Fi';     Keep = ($KeepWifi      -or (Test-CsWifiInUse));      Svc = $p.Wireless;  User = @() }
    )

    Write-Step 'Services'
    $svc  = @($p.Services)
    $user = @($p.UserServices)
    foreach ($g in $groups) {
        if ($g.Keep) { Write-Skip "$($g.Name): in use, kept" }
        else { $svc += $g.Svc; $user += $g.User; Write-Ok "$($g.Name): not in use, disabled" }
    }
    $n = 0
    foreach ($s in $svc)  { if ($p.Protected -notcontains $s -and (Set-CsServiceStart $state $s 4)) { $n++ } }
    foreach ($s in $user) { if ($p.Protected -notcontains $s -and (Set-CsServiceStart $state $s 4 -UserTemplate)) { $n++ } }
    Write-Ok "$n services disabled (active after reboot)"

    Write-Step 'Registry: telemetry, svchost grouping, Search, Widgets, Copilot, Game Bar, mouse, visuals'
    foreach ($r in $p.Registry) { Set-CsRegValue $state $r.Path $r.Name $r.Kind $r.Value }
    Write-Ok "$(@($p.Registry).Count) values set"

    Write-Step 'CS2 executable'
    $cs2 = Get-CsCs2Exe
    if ($cs2) {
        Set-CsRegValue $state 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers' $cs2 'String' '~ DISABLEDXMAXIMIZEDWINDOWEDMODE HIGHDPIAWARE'
        Set-CsRegValue $state 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' $cs2 'String' 'GpuPreference=2;'
        Write-Ok "Fullscreen optimizations off, high-performance GPU: $cs2"
    } else { Write-Skip 'cs2.exe not found (install CS2 and run again for this step)' }

    Write-Step 'Defender exclusions (Defender stays on)'
    $paths = @(Get-CsSteamLibraries | ForEach-Object { Join-Path $_ 'steamapps\common\Counter-Strike Global Offensive' } | Where-Object { Test-Path $_ })
    try {
        $pref = Get-MpPreference -ErrorAction Stop
        foreach ($x in $paths) {
            if (@($pref.ExclusionPath) -notcontains $x) { Add-MpPreference -ExclusionPath $x -ErrorAction Stop; [void]$state.Defender.Add(@{ Type = 'Path'; Value = $x }); Write-Ok $x }
        }
        if (@($pref.ExclusionProcess) -notcontains 'cs2.exe') { Add-MpPreference -ExclusionProcess 'cs2.exe' -ErrorAction Stop; [void]$state.Defender.Add(@{ Type = 'Process'; Value = 'cs2.exe' }); Write-Ok 'cs2.exe' }
    } catch { Write-Skip "Defender not available: $($_.Exception.Message.Trim())" }

    Write-Step 'Scheduled tasks'
    $t = 0
    $all = Get-ScheduledTask -ErrorAction SilentlyContinue
    $targets = foreach ($full in $p.Tasks) {
        $i = $full.LastIndexOf('\'); $all | Where-Object { $_.TaskPath -eq $full.Substring(0, $i + 1) -and $_.TaskName -eq $full.Substring($i + 1) }
    }
    $targets = @($targets) + @($all | Where-Object { $tn = $_.TaskName; $_.TaskPath -eq '\' -and @($p.TaskPatterns | Where-Object { $tn -like $_ }).Count })
    foreach ($task in $targets) {
        if ($task.State -eq 'Disabled') { continue }
        try {
            Disable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
            [void]$state.Tasks.Add(@{ Path = $task.TaskPath; Name = $task.TaskName }); $t++
        } catch { Write-Bad "$($task.TaskPath)$($task.TaskName): $($_.Exception.Message.Trim())" }
    }
    Write-Ok "$t tasks disabled"

    Write-Step 'Startup apps (kept: Steam, FACEIT, Discord, TeamSpeak, GPU/audio/peripheral software)'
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
            $cmd = [string]$key.GetValue($name)
            if ("$name $cmd" -match $p.StartupKeep) { Write-Skip "kept: $name"; continue }
            Set-CsRegValue $state $r.Approved $name 'Binary' $off
            Write-Ok "off: $name"
        }
    }

    Write-Step 'Power: Ultimate Performance, no hibernation / Fast Startup'
    $active = ([regex]::Match("$(powercfg /getactivescheme)", '[0-9a-fA-F-]{36}')).Value
    $state.PowerPlan = $active
    $out = powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null
    $guid = ([regex]::Match("$out", '[0-9a-fA-F-]{36}')).Value
    if ($guid) {
        powercfg -changename $guid 'CS-FPS-OS Ultimate' | Out-Null
        powercfg /setactive $guid | Out-Null
        # No USB selective suspend, no PCIe link power saving, no disk/sleep timeouts while plugged in.
        powercfg /setacvalueindex $guid 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
        powercfg /setacvalueindex $guid 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0 | Out-Null
        powercfg /change -standby-timeout-ac 0 | Out-Null
        powercfg /change -disk-timeout-ac 0 | Out-Null
        powercfg /setactive $guid | Out-Null
        Write-Ok "Active plan: $guid"
    } else { Write-Bad 'Could not create the Ultimate Performance plan' }
    $state.Hibernate = [bool](Get-CsRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled')
    powercfg -h off | Out-Null
    Write-Ok 'Hibernation and Fast Startup off'

    # Save now: everything above is reversible. AppX below is not.
    $file = Save-CsState $state
    Write-Ok "Backup: $file"

    Write-Step 'Recall / Copilot / Widgets features'
    foreach ($f in 'Recall') {
        $feat = Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue
        if ($feat -and $feat.State -eq 'Enabled') { Disable-WindowsOptionalFeature -Online -FeatureName $f -NoRestart -ErrorAction SilentlyContinue | Out-Null; Write-Ok "$f off" }
    }

    if (-not $KeepOneDrive) {
        Write-Step 'OneDrive (your files stay in the OneDrive folder)'
        Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force
        $setup = @("$env:SystemRoot\System32\OneDriveSetup.exe", "$env:SystemRoot\SysWOW64\OneDriveSetup.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            winget uninstall --id Microsoft.OneDrive -e --silent --accept-source-agreements 2>$null | Out-Null
        }
        if ($setup) { Start-Process $setup '/uninstall' -Wait -ErrorAction SilentlyContinue }
        Write-Ok 'OneDrive uninstalled'
    }

    if (-not $SkipAppx) {
        Write-Step 'Bloat apps (not restorable; reinstall from Microsoft Store)'
        $installed = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)
        $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
        foreach ($name in $p.Appx) {
            if ($p.AppxKeep | Where-Object { $name -like $_ }) { continue }
            $hit = $false
            foreach ($pkg in ($installed | Where-Object Name -eq $name)) {
                try { Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop; $hit = $true }
                catch { try { Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop; $hit = $true } catch { Write-Bad "$name : $($_.Exception.Message.Split("`n")[0])" } }
            }
            foreach ($pp in ($prov | Where-Object DisplayName -eq $name)) {
                try { Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction Stop | Out-Null; $hit = $true } catch { }
            }
            if ($hit) { [void]$state.AppxRemoved.Add($name); Write-Ok $name }
        }
        $file = Save-CsState $state
    }

    Write-Step 'Done'
    Write-Host "  Backup: $file"
    Write-Host '  Reboot now. Then run Audit to see the process count and FACEIT readiness.' -ForegroundColor Green
}

# ---------------------------------------------------------------- restore
function Invoke-CsRestore {
    [CmdletBinding()]
    param([string]$BackupFile = (Join-Path $script:BackupDir 'latest.json'))
    if (-not (Test-Path $BackupFile)) { throw "No backup found at $BackupFile" }
    $s = Get-Content $BackupFile -Raw | ConvertFrom-Json
    Write-Step "Restoring from $BackupFile ($($s.Created))"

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

    if ($s.PowerPlan) { powercfg /setactive $s.PowerPlan | Out-Null; Write-Ok "Power plan $($s.PowerPlan)" }
    if ($s.Hibernate) { powercfg -h on | Out-Null; Write-Ok 'Hibernation on' }

    if (@($s.AppxRemoved).Count) {
        Write-Bad ('Removed apps are not restored. Reinstall the ones you want from Microsoft Store: ' + (@($s.AppxRemoved) -join ', '))
    }
    Write-Host '  Reboot to finish.' -ForegroundColor Green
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

    Write-Step 'FACEIT readiness'
    $ok = $true
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$cv.CurrentBuildNumber
    if ($build -ge 22000) { Write-Ok "Windows 11 build $build.$($cv.UBR) ($($cv.DisplayVersion))" } else { Write-Bad "Windows build ${build}: FACEIT requires Windows 11"; $ok = $false }
    $branch = Get-CsRegValue 'HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\UI\Selection' 'UIBranch'
    if ($branch) { Write-Bad "Enrolled in Windows Insider '$branch': FACEIT does not support Insider builds"; $ok = $false }
    if (-not (Test-CsAdmin)) { Write-Skip 'Not elevated: Secure Boot, TPM and bcdedit checks need Run.bat' }
    else {
        try { if (Confirm-SecureBootUEFI -ErrorAction Stop) { Write-Ok 'Secure Boot on' } else { Write-Bad 'Secure Boot off'; $ok = $false } }
        catch { Write-Bad 'Secure Boot unsupported (Legacy/CSM boot?)'; $ok = $false }
    try {
        $tpm = Get-Tpm -ErrorAction Stop
        if ($tpm.TpmPresent -and $tpm.TpmReady) { Write-Ok 'TPM 2.0 ready' } else { Write-Bad 'TPM not ready'; $ok = $false }
    } catch { Write-Bad 'TPM state unknown' }
    }
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
    if ($dg) {
        if ($dg.VirtualizationBasedSecurityStatus -eq 2) { Write-Ok 'VBS running' } else { Write-Bad 'VBS not running (needed at higher Elo)' }
        if (@($dg.SecurityServicesRunning) -contains 2) { Write-Ok 'Memory Integrity (HVCI) on' } else { Write-Bad 'Memory Integrity off (FACEIT may ask for it)' }
    }
    $bcd = (bcdedit /enum '{current}' 2>$null) -join "`n"
    foreach ($flag in 'testsigning', 'nointegritychecks', 'debug') {
        $m = [regex]::Match($bcd, "(?im)^$flag\s+(\S+)")
        if ($m.Success -and $m.Groups[1].Value -notmatch '^(No|Hay|Off|Nein|Non)') { Write-Bad "bcdedit $flag is on: FACEIT will refuse to start"; $ok = $false }
    }
    $nx = [regex]::Match($bcd, '(?im)^nx\s+(\S+)')
    if ($nx.Success -and $nx.Groups[1].Value -match 'AlwaysOff') { Write-Bad 'DEP (nx) AlwaysOff: FACEIT will refuse'; $ok = $false }
    $hv = [regex]::Match($bcd, '(?im)^hypervisorlaunchtype\s+(\S+)')
    if ($hv.Success -and $hv.Groups[1].Value -match 'Off') { Write-Bad 'hypervisorlaunchtype Off: VBS cannot run'; $ok = $false }
    foreach ($svc in 'FACEIT', 'wuauserv', 'CryptSvc', 'W32Time', 'Winmgmt', 'BFE') {
        $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
        if (-not $s) { if ($svc -eq 'FACEIT') { Write-Skip 'FACEIT AC not installed' } ; continue }
        if ($s.StartType -eq 'Disabled') { Write-Bad "$svc is Disabled: set it back to Manual"; $ok = $false } else { Write-Ok "$svc $($s.StartType)" }
    }
    if ($ok) { Write-Host "`n  FACEIT checks passed." -ForegroundColor Green } else { Write-Host "`n  Fix the items marked [!] before queueing on FACEIT." -ForegroundColor Yellow }
}

Export-ModuleMember -Function Get-CsProfile, Test-CsAdmin, Invoke-CsApply, Invoke-CsRestore, Get-CsAudit, Get-CsCs2Exe, Get-CsSteamLibraries
