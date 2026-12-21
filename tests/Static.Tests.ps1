# Static safety checks. Run: Invoke-Pester .\tests
# They stop anyone from adding a change that FACEIT, Steam or Windows itself depends on.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    $cfg = Import-PowerShellDataFile (Join-Path $root 'src\profile.psd1')
    $code = (Get-ChildItem $root -Recurse -Include *.ps1, *.psm1 -Exclude *.Tests.ps1 | ForEach-Object { Get-Content $_.FullName -Raw }) -join "`n"
    $disabled = @($cfg.Services) + $cfg.UserServices + @($cfg.Groups | ForEach-Object { $_.Services; $_.UserServices })
}

Describe 'FACEIT / Steam safety' {
    It 'never disables a protected service' {
        $hit = $disabled | Where-Object { $cfg.Protected -contains $_ }
        $hit | Should -BeNullOrEmpty
    }
    It 'keeps the services FACEIT checks' {
        foreach ($s in 'FACEIT', 'Steam Client Service', 'wuauserv', 'UsoSvc', 'WaaSMedicSvc', 'CryptSvc', 'W32Time', 'Winmgmt', 'BFE', 'mpssvc', 'TBS', 'HvHost', 'SecurityHealthService', 'TextInputManagementService', 'Audiosrv') {
            $cfg.Protected | Should -Contain $s
        }
    }
    It 'has no duplicate service entries' {
        ($disabled | Group-Object | Where-Object Count -gt 1) | Should -BeNullOrEmpty
    }
    It 'never writes bcdedit or touches VBS / HVCI / Secure Boot / mitigations' {
        $code | Should -Not -Match 'bcdedit\s+/(set|deletevalue|debug)'
        $code | Should -Not -Match 'Set-ProcessMitigation|FeatureSettingsOverride|VulnerableDriverBlocklist'
        ($cfg.Registry | Where-Object { $_.Path -match 'DeviceGuard|HypervisorEnforcedCodeIntegrity|SecureBoot|CI\\Config' }) | Should -BeNullOrEmpty
    }
    It 'never disables Defender or Windows Update outright' {
        ($cfg.Registry | Where-Object { $_.Name -match 'DisableAntiSpyware|DisableRealtimeMonitoring|NoAutoUpdate|DisableWindowsUpdateAccess' }) | Should -BeNullOrEmpty
    }
    It 'keeps AppX frameworks, Store and the Security UI' {
        foreach ($k in 'Microsoft.VCLibs*', 'Microsoft.UI.Xaml*', 'Microsoft.DesktopAppInstaller', 'Microsoft.WindowsStore', 'Microsoft.SecHealthUI') { $cfg.AppxKeep | Should -Contain $k }
        foreach ($a in $cfg.Appx) { ($cfg.AppxKeep | Where-Object { $a -like $_ }) | Should -BeNullOrEmpty }
    }
    It 'never touches the power plan' {
        $code | Should -Not -Match 'powercfg|Set-CimInstance.*PowerPlan'
    }
    It 'only uses known hardware detectors' {
        foreach ($g in $cfg.Groups) { $g.Detect | Should -BeIn @('Printer', 'Bluetooth', 'Wifi', 'Laptop', 'Touch', 'XboxPad', 'Hdd', 'Domain') }
    }
    It 'keeps TCP/IP, IPv6, QoS scheduler and SMB client bound' {
        foreach ($b in 'ms_tcpip', 'ms_tcpip6', 'ms_pacer', 'ms_msclient') { $cfg.NicBindings | Should -Not -Contain $b }
    }
    It 'keeps Steam, FACEIT, security, touchpad and OEM tools at startup' {
        foreach ($n in 'Steam "C:\Program Files (x86)\Steam\steam.exe"', 'FACEIT', 'Discord', 'TeamSpeak3', 'Bitdefender Agent', 'SynTPEnh', 'ArmouryCrate', 'RtkAudUService') {
            [regex]::IsMatch($n, '\b(?:' + $cfg.StartupKeep + ')', 'IgnoreCase, CultureInvariant') | Should -BeTrue -Because $n
        }
    }
    It 'does not keep an app just because its path contains "Program Files"' {
        foreach ($n in 'Spotify "C:\Program Files\Spotify\Spotify.exe"', 'OneDrive "C:\Program Files\Microsoft OneDrive\OneDrive.exe"', 'MicrosoftEdgeAutoLaunch "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"') {
            [regex]::IsMatch($n, '\b(?:' + $cfg.StartupKeep + ')', 'IgnoreCase, CultureInvariant') | Should -BeFalse -Because $n
        }
    }
    It 'keeps PPPoE / dial-up and taskbar calendar services' {
        foreach ($s in 'RasMan', 'RasAuto', 'SstpSvc', 'TapiSrv', 'UnistoreSvc', 'UserDataSvc') { $cfg.Protected | Should -Contain $s }
    }
    It 'keeps Bluetooth pairing UI together with Bluetooth' {
        $bt = $cfg.Groups | Where-Object Detect -eq 'Bluetooth'
        foreach ($s in 'DevicePickerUserSvc', 'DevicesFlowUserSvc', 'ConsentUxUserSvc') { $bt.UserServices | Should -Contain $s }
    }
    It 'lets Windows Update download on its own (FACEIT blocks unpatched PCs)' {
        ($cfg.Registry | Where-Object { $_.Name -in 'AUOptions', 'NoAutoUpdate', 'DeferQualityUpdates' }) | Should -BeNullOrEmpty
    }
}

Describe 'Security model' {
    BeforeAll { Import-Module (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\CSFPSOS.psm1') -Force -DisableNameChecking }
    It 'Restore rejects registry paths CS-FPS-OS never writes' {
        InModuleScope CSFPSOS {
            $allow = Get-CsRestoreAllowList (Get-CsProfile)
            foreach ($path in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager', 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\sethc.exe') {
                Test-CsRestoreRegistry ([pscustomobject]@{ Path = $path; Name = 'x'; Existed = $true; Kind = 'String'; Value = 'evil' }) $allow | Should -BeFalse -Because $path
            }
        }
    }
    It 'Restore rejects other values in a key CS-FPS-OS does write to' {
        InModuleScope CSFPSOS {
            $allow = Get-CsRestoreAllowList (Get-CsProfile)
            foreach ($e in @(
                    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control'; Name = 'LsaBootCheck' }
                    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoUpdate' }
                    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\Tcpip_{12345678-1234-1234-1234-123456789abc}'; Name = 'NameServerList' })) {
                Test-CsRestoreRegistry ([pscustomobject]@{ Path = $e.Path; Name = $e.Name; Existed = $true; Kind = 'DWord'; Value = 1 }) $allow | Should -BeFalse -Because $e.Name
            }
        }
    }
    It 'Restore accepts its own settings' {
        InModuleScope CSFPSOS {
            $allow = Get-CsRestoreAllowList (Get-CsProfile)
            Test-CsRestoreRegistry ([pscustomobject]@{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control'; Name = 'SvcHostSplitThresholdInKB'; Existed = $false; Kind = $null; Value = $null }) $allow | Should -BeTrue
            Test-CsRestoreRegistry ([pscustomobject]@{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\NetBT\Parameters\Interfaces\Tcpip_{12345678-1234-1234-1234-123456789abc}'; Name = 'NetbiosOptions'; Existed = $true; Kind = 'DWord'; Value = 0 }) $allow | Should -BeTrue
        }
    }
    It 'adds no Defender exclusion unless asked' {
        InModuleScope CSFPSOS -Parameters @{ Library = "$TestDrive" } {
            param($Library)
            $game = Join-Path $Library 'steamapps\common\Counter-Strike Global Offensive'
            New-Item -ItemType Directory $game | Out-Null
            Mock Get-CsSteamLibraries { $Library }
            Mock Get-CsCs2Exe { }
            Mock Get-MpPreference { [pscustomobject]@{ ExclusionPath = @() } }
            Mock Add-MpPreference { }
            Step-CS2 (New-CsState 'CS2') (Get-CsProfile) @{}
            Should -Invoke Add-MpPreference -Times 0 -Exactly
            Step-CS2 (New-CsState 'CS2') (Get-CsProfile) @{ DefenderExclusion = $true }
            Should -Invoke Add-MpPreference -Times 1 -Exactly -ParameterFilter { $ExclusionPath -eq $game }
        }
    }
    It 'locks the backup folder to Administrators and SYSTEM' {
        $code | Should -Match 'SetAccessRuleProtection\(\$true'
        $code | Should -Match 'Test-CsTrustedFile'
    }
    It 'matches names without depending on the user culture' {
        InModuleScope CSFPSOS {
            $old = [Threading.Thread]::CurrentThread.CurrentCulture
            try {
                [Threading.Thread]::CurrentThread.CurrentCulture = 'tr-TR'
                Test-CsMatch 'FACEIT' 'faceit' | Should -BeTrue
            } finally { [Threading.Thread]::CurrentThread.CurrentCulture = $old }
        }
    }
}

Describe 'KeepOneDrive' {
    BeforeAll {
        Import-Module (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\CSFPSOS.psm1') -Force -DisableNameChecking
        Mock -ModuleName CSFPSOS Get-ScheduledTask {
            foreach ($n in 'OneDrive Reporting Task-S-1', 'MicrosoftEdgeUpdateTaskMachineCore') { [pscustomobject]@{ TaskPath = '\'; TaskName = $n; State = 'Ready' } }
        }
    }
    It 'leaves the OneDrive tasks alone, and only those' {
        InModuleScope CSFPSOS {
            @(Get-CsTaskTargets (Get-CsProfile) $false).TaskName | Should -Contain 'OneDrive Reporting Task-S-1'
            @(Get-CsTaskTargets (Get-CsProfile) $true).TaskName | Should -Be @('MicrosoftEdgeUpdateTaskMachineCore')
        }
    }
    It 'does not write the policy that stops OneDrive from syncing' {
        InModuleScope CSFPSOS {
            Mock Set-CsRegValue { $false }
            Mock Get-WindowsOptionalFeature { }
            Step-Tweaks $null (Get-CsProfile) @{ KeepOneDrive = $true }
            Should -Invoke Set-CsRegValue -Times 0 -Exactly -ParameterFilter { $Name -eq 'DisableFileSyncNGSC' }
            Step-Tweaks $null (Get-CsProfile) @{}
            Should -Invoke Set-CsRegValue -Times 1 -Exactly -ParameterFilter { $Name -eq 'DisableFileSyncNGSC' }
        }
    }
    It 'is a switch of every script it affects' {
        foreach ($s in 'All', 'Tweaks', 'Tasks', 'Apps') { (Get-Command (Join-Path $root "scripts\$s.ps1")).Parameters.Keys | Should -Contain 'KeepOneDrive' }
    }
}

Describe 'Scripts parse' {
    It '<_> has no syntax errors' -ForEach @(Get-ChildItem (Split-Path -Parent $PSScriptRoot) -Recurse -Include *.ps1, *.psm1 | ForEach-Object FullName) {
        $errs = $null
        [System.Management.Automation.Language.Parser]::ParseFile($_, [ref]$null, [ref]$errs) | Out-Null
        $errs | Should -BeNullOrEmpty
    }
    # "if (...) { ... } -ForegroundColor Red" parses, but runs "-ForegroundColor" as a command.
    It '<_> has no parameter left outside its command' -ForEach @(Get-ChildItem (Split-Path -Parent $PSScriptRoot) -Recurse -Include *.ps1, *.psm1 | ForEach-Object FullName) {
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($_, [ref]$null, [ref]$null)
        $stray = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and "$($n.CommandElements[0].Extent.Text)" -like '-*' }, $true)
        ($stray | ForEach-Object { "line $($_.Extent.StartLineNumber): $($_.Extent.Text)" }) | Should -BeNullOrEmpty
    }
}
