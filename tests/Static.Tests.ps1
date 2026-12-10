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
    It 'keeps Steam and FACEIT at startup' {
        foreach ($n in 'Steam', 'FACEIT', 'Discord', 'TeamSpeak3') { [regex]::IsMatch($n, $cfg.StartupKeep, 'IgnoreCase, CultureInvariant') | Should -BeTrue }
    }
}

Describe 'Scripts parse' {
    It '<_> has no syntax errors' -ForEach @(Get-ChildItem (Split-Path -Parent $PSScriptRoot) -Recurse -Include *.ps1, *.psm1 | ForEach-Object FullName) {
        $errs = $null
        [System.Management.Automation.Language.Parser]::ParseFile($_, [ref]$null, [ref]$errs) | Out-Null
        $errs | Should -BeNullOrEmpty
    }
}
