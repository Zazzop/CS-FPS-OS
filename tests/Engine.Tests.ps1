# Unit tests for the engine: backup recording, preview and restore. Run: Invoke-Pester .\tests
# Every cmdlet that could change the PC is mocked in BeforeEach; files go to TestDrive only.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src\CSFPSOS.psm1') -Force -DisableNameChecking

    # Stand-in for a RegistryKey: Values = @{ Name = @{ Kind; Value } }
    function New-FakeKey([hashtable]$Values) {
        $key = [pscustomobject]@{ Values = $Values }
        $key | Add-Member ScriptMethod GetValueNames { @($this.Values.Keys) }
        $key | Add-Member ScriptMethod GetValueKind { param($n) $this.Values[$n].Kind }
        $key | Add-Member ScriptMethod GetValue { param($n) if ($this.Values.ContainsKey($n)) { $this.Values[$n].Value } }
        $key
    }
    function New-TestState {
        [pscustomobject]@{ Registry = New-Object System.Collections.ArrayList; Services = New-Object System.Collections.ArrayList }
    }
    function Invoke-SetRegValue($State, [string]$Kind, $Value, [bool]$Preview = $false) {
        InModuleScope CSFPSOS -Parameters @{ S = $State; K = $Kind; V = $Value; Pv = $Preview } {
            param($S, $K, $V, $Pv)
            $script:Preview = $Pv
            try { Set-CsRegValue $S 'HKLM:\SOFTWARE\CsFpsOsTest' 'Sample' $K $V } finally { $script:Preview = $false }
        }
    }
    function Invoke-SetServiceStart($State, [bool]$UserTemplate = $false, [bool]$Preview = $false) {
        InModuleScope CSFPSOS -Parameters @{ S = $State; U = $UserTemplate; Pv = $Preview } {
            param($S, $U, $Pv)
            $script:Preview = $Pv
            try { Set-CsServiceStart $S 'CsFpsOsTestSvc' 4 -UserTemplate:$U } finally { $script:Preview = $false }
        }
    }
    # Writes a version 2 backup with the given sections and runs Restore-CsBackup on it.
    function Invoke-RestoreBackup([hashtable]$Sections) {
        $backup = @{ Version = 2; Created = '2026-01-01T00:00:00' }
        foreach ($k in 'Registry', 'Services', 'Tasks', 'Defender', 'NicProps', 'NicBindings', 'NicPower', 'QosPolicies', 'AppxRemoved') { $backup[$k] = @() }
        foreach ($k in $Sections.Keys) { $backup[$k] = @($Sections[$k]) }
        $file = Join-Path $TestDrive 'backup-unit.json'
        $backup | ConvertTo-Json -Depth 6 | Set-Content $file -Encoding UTF8
        InModuleScope CSFPSOS -Parameters @{ F = $file } {
            param($F)
            $allow = @{ Paths = @('HKLM:\SOFTWARE\CsFpsOsTest'); Services = @('CsFpsOsTestSvc'); Tasks = @('\|CsFpsOsTestTask') }
            Restore-CsBackup $F $allow (Get-CsProfile)
        }
    }
}

Describe 'Engine' {
    BeforeEach {
        # Safety net: nothing below may reach the real system.
        foreach ($c in 'New-Item', 'New-ItemProperty', 'Set-ItemProperty', 'Remove-ItemProperty', 'Move-Item', 'Set-Acl',
            'Enable-ScheduledTask', 'Set-NetAdapterAdvancedProperty', 'Set-NetAdapterPowerManagement',
            'Enable-NetAdapterBinding', 'Remove-NetQosPolicy', 'Remove-MpPreference', 'Get-NetAdapter', 'Write-Host') {
            Mock $c -ModuleName CSFPSOS { }
        }
    }

    Context 'Set-CsRegValue' {
        BeforeEach {
            $script:fakeKey = New-FakeKey @{ Sample = @{ Kind = 'DWord'; Value = 1 } }
            Mock Test-Path -ModuleName CSFPSOS { $true }
            Mock Get-Item -ModuleName CSFPSOS { $script:fakeKey }
        }
        It 'records the old value and kind, then writes the new one' {
            $s = New-TestState
            Invoke-SetRegValue $s 'DWord' 0 | Should -BeTrue
            Should -Invoke New-ItemProperty -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $Name -eq 'Sample' -and $Value -eq 0 }
            $s.Registry.Count | Should -Be 1
            $s.Registry[0].Existed | Should -BeTrue
            $s.Registry[0].Kind | Should -Be 'DWord'
            $s.Registry[0].Value | Should -Be 1
        }
        It 'records that a value did not exist, so Restore removes it' {
            $script:fakeKey = New-FakeKey @{}
            $s = New-TestState
            Invoke-SetRegValue $s 'DWord' 0 | Should -BeTrue
            $s.Registry[0].Existed | Should -BeFalse
            $s.Registry[0].Kind | Should -BeNullOrEmpty
        }
        It 'does nothing when the value is already set' {
            $s = New-TestState
            Invoke-SetRegValue $s 'DWord' 1 | Should -BeFalse
            Should -Invoke New-ItemProperty -ModuleName CSFPSOS -Times 0 -Exactly
            $s.Registry.Count | Should -Be 0
        }
        It 'treats 0xFFFFFFFF and the stored -1 as the same DWord' {
            $script:fakeKey = New-FakeKey @{ Sample = @{ Kind = 'DWord'; Value = -1 } }
            Invoke-SetRegValue (New-TestState) 'DWord' 4294967295 | Should -BeFalse
        }
        It 'writes when only the value kind differs' {
            $script:fakeKey = New-FakeKey @{ Sample = @{ Kind = 'String'; Value = '1' } }
            Invoke-SetRegValue (New-TestState) 'DWord' 1 | Should -BeTrue
        }
        It 'reports the change but writes and records nothing in Preview' {
            Mock Test-Path -ModuleName CSFPSOS { $false }
            $s = New-TestState
            Invoke-SetRegValue $s 'DWord' 0 $true | Should -BeTrue
            Should -Invoke New-Item -ModuleName CSFPSOS -Times 0 -Exactly
            Should -Invoke New-ItemProperty -ModuleName CSFPSOS -Times 0 -Exactly
            $s.Registry.Count | Should -Be 0
        }
    }

    Context 'Set-CsServiceStart' {
        BeforeEach {
            $script:svcKey = @{ Start = 3; UserServiceFlags = 3 }
            Mock Test-Path -ModuleName CSFPSOS { $true }
            Mock Get-CsRegValue -ModuleName CSFPSOS { $script:svcKey[$Name] }
        }
        It 'skips a service that is not installed' {
            Mock Test-Path -ModuleName CSFPSOS { $false }
            $s = New-TestState
            Invoke-SetServiceStart $s | Should -BeFalse
            Should -Invoke Set-ItemProperty -ModuleName CSFPSOS -Times 0 -Exactly
            $s.Services.Count | Should -Be 0
        }
        It 'records the old start type' {
            $s = New-TestState
            Invoke-SetServiceStart $s | Should -BeTrue
            Should -Invoke Set-ItemProperty -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $Name -eq 'Start' -and $Value -eq 4 }
            $s.Services[0].Name | Should -Be 'CsFpsOsTestSvc'
            $s.Services[0].Start | Should -Be 3
        }
        It 'records UserServiceFlags for per-user templates' {
            $s = New-TestState
            Invoke-SetServiceStart $s $true | Should -BeTrue
            Should -Invoke Set-ItemProperty -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $Name -eq 'UserServiceFlags' -and $Value -eq 0 }
            $s.Services[0].UserTemplate | Should -BeTrue
            $s.Services[0].UserServiceFlags | Should -Be 3
        }
        It 'leaves an already disabled service alone' {
            $script:svcKey = @{ Start = 4 }
            Invoke-SetServiceStart (New-TestState) | Should -BeFalse
        }
        It 'does not record a service that Windows refused to change' {
            Mock Set-ItemProperty -ModuleName CSFPSOS { throw 'Access denied' }
            $s = New-TestState
            Invoke-SetServiceStart $s | Should -BeFalse
            $s.Services.Count | Should -Be 0
        }
        It 'writes and records nothing in Preview' {
            $s = New-TestState
            Invoke-SetServiceStart $s $true $true | Should -BeTrue
            Should -Invoke Set-ItemProperty -ModuleName CSFPSOS -Times 0 -Exactly
            $s.Services.Count | Should -Be 0
        }
    }

    Context 'Invoke-CsRun' {
        It 'refuses to apply without administrator rights' {
            Mock Test-CsAdmin -ModuleName CSFPSOS { $false }
            Mock Initialize-CsBackupDir -ModuleName CSFPSOS { }
            Mock Step-CS2 -ModuleName CSFPSOS { }
            { Invoke-CsRun -Steps CS2 } | Should -Throw '*Administrator*'
            Should -Invoke Step-CS2 -ModuleName CSFPSOS -Times 0 -Exactly
        }
        It 'saves the backup even when a step fails halfway' {
            Mock Test-CsAdmin -ModuleName CSFPSOS { $true }
            Mock Get-CsUserMismatch -ModuleName CSFPSOS { $null }
            Mock Initialize-CsBackupDir -ModuleName CSFPSOS { }
            Mock Start-Transcript -ModuleName CSFPSOS { }
            Mock Stop-Transcript -ModuleName CSFPSOS { }
            Mock Enable-ComputerRestore -ModuleName CSFPSOS { throw 'not in a test' }
            Mock Checkpoint-Computer -ModuleName CSFPSOS { }
            Mock Set-CsRegValue -ModuleName CSFPSOS { $false }
            Mock Save-CsState -ModuleName CSFPSOS { }
            Mock Step-CS2 -ModuleName CSFPSOS { throw 'step failed' }
            { Invoke-CsRun -Steps CS2 } | Should -Throw '*step failed*'
            Should -Invoke Save-CsState -ModuleName CSFPSOS -Times 1 -Exactly
        }
    }

    Context 'Invoke-CsRestore' {
        BeforeEach {
            Mock Test-CsAdmin -ModuleName CSFPSOS { $true }
            Mock Initialize-CsBackupDir -ModuleName CSFPSOS { }
            Mock Test-CsTrustedFile -ModuleName CSFPSOS { $true }
            Mock Get-CsRestoreAllowList -ModuleName CSFPSOS { @{} }
            $script:restored = New-Object System.Collections.ArrayList
            Mock Restore-CsBackup -ModuleName CSFPSOS { [void]$script:restored.Add((Split-Path $File -Leaf)) }
            $script:backupDir = Join-Path $TestDrive ([guid]::NewGuid().ToString())
            New-Item -ItemType Directory $script:backupDir | Out-Null
            $script:oldDir = InModuleScope CSFPSOS -Parameters @{ D = $script:backupDir } { param($D) $script:BackupDir; $script:BackupDir = $D }
        }
        AfterEach { InModuleScope CSFPSOS -Parameters @{ D = $script:oldDir } { param($D) $script:BackupDir = $D } }

        It 'restores when there is exactly one backup (v1.1.0 regression)' {
            Set-Content (Join-Path $script:backupDir 'backup-20260101-000000.json') '{}'
            { Invoke-CsRestore } | Should -Not -Throw
            @($script:restored) | Should -Be @('backup-20260101-000000.json')
            Should -Invoke Move-Item -ModuleName CSFPSOS -Times 1 -Exactly
        }
        It 'accepts a single -BackupFile' {
            $f = Join-Path $script:backupDir 'backup-20260101-000000.json'
            Set-Content $f '{}'
            { Invoke-CsRestore -BackupFile $f } | Should -Not -Throw
            $script:restored.Count | Should -Be 1
        }
        It 'restores several backups newest first' {
            foreach ($n in '20260102', '20260103', '20260101') { Set-Content (Join-Path $script:backupDir "backup-$n-000000.json") '{}' }
            Invoke-CsRestore
            @($script:restored) | Should -Be @('backup-20260103-000000.json', 'backup-20260102-000000.json', 'backup-20260101-000000.json')
        }
        It 'does nothing when there is no backup' {
            { Invoke-CsRestore } | Should -Not -Throw
            $script:restored.Count | Should -Be 0
        }
        It 'keeps the entries that failed, so Restore can be run again' {
            $f = Join-Path $script:backupDir 'backup-20260101-000000.json'
            Set-Content $f '{}'
            New-Item -ItemType Directory (Join-Path $script:backupDir 'restored') | Out-Null
            Mock Restore-CsBackup -ModuleName CSFPSOS { [pscustomobject]@{ File = ''; Services = @([pscustomobject]@{ Name = 'Left' }) } }
            Mock Save-CsState -ModuleName CSFPSOS { }
            Invoke-CsRestore
            Should -Invoke Move-Item -ModuleName CSFPSOS -Times 0 -Exactly
            Should -Invoke Save-CsState -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $State.File -eq $f -and $State.Services[0].Name -eq 'Left' }
            Join-Path $script:backupDir 'restored\backup-20260101-000000.json' | Should -Exist
        }
        It 'skips a backup with an untrusted owner and leaves it in place' {
            Set-Content (Join-Path $script:backupDir 'backup-20260101-000000.json') '{}'
            Mock Test-CsTrustedFile -ModuleName CSFPSOS { $false }
            Invoke-CsRestore
            $script:restored.Count | Should -Be 0
            Should -Invoke Move-Item -ModuleName CSFPSOS -Times 0 -Exactly
        }
    }

    Context 'Restore-CsBackup' {
        BeforeEach {
            Mock Test-Path -ModuleName CSFPSOS { $true }
            Mock Resolve-CsAdapterName -ModuleName CSFPSOS { 'TestNic' }
        }
        It 'undoes registry values in reverse, so the original value wins' {
            $script:written = New-Object System.Collections.ArrayList
            Mock New-ItemProperty -ModuleName CSFPSOS { [void]$script:written.Add($Value) }
            $e = @{ Path = 'HKLM:\SOFTWARE\CsFpsOsTest'; Name = 'Sample'; Existed = $true; Kind = 'DWord' }
            Invoke-RestoreBackup @{ Registry = @(($e + @{ Value = 11 }), ($e + @{ Value = 22 })) }
            @($script:written) | Should -Be @(22, 11)
        }
        It 'removes a value that did not exist before' {
            Invoke-RestoreBackup @{ Registry = @{ Path = 'HKLM:\SOFTWARE\CsFpsOsTest'; Name = 'Sample'; Existed = $false; Kind = $null; Value = $null } }
            Should -Invoke Remove-ItemProperty -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $Name -eq 'Sample' }
            Should -Invoke New-ItemProperty -ModuleName CSFPSOS -Times 0 -Exactly
        }
        It 'rejects registry, service and task entries outside the allow-list' {
            Invoke-RestoreBackup @{
                Registry = @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Name = 'x'; Existed = $true; Kind = 'String'; Value = 'evil.exe' }
                Services = @{ Name = 'WinDefend'; Start = 4; UserTemplate = $false; UserServiceFlags = $null }
                Tasks    = @{ Path = '\'; Name = 'EvilTask' }
            }
            Should -Invoke New-ItemProperty -ModuleName CSFPSOS -Times 0 -Exactly
            Should -Invoke Set-ItemProperty -ModuleName CSFPSOS -Times 0 -Exactly
            Should -Invoke Enable-ScheduledTask -ModuleName CSFPSOS -Times 0 -Exactly
        }
        It 'restores its own service, and rejects an invalid start type' {
            $e = @{ Name = 'CsFpsOsTestSvc'; UserTemplate = $false; UserServiceFlags = $null }
            Invoke-RestoreBackup @{ Services = @(($e + @{ Start = 3 }), ($e + @{ Start = 9 })) }
            Should -Invoke Set-ItemProperty -ModuleName CSFPSOS -Times 1 -Exactly
            Should -Invoke Set-ItemProperty -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $Name -eq 'Start' -and $Value -eq 3 }
        }
        It 'rejects unknown adapter keywords, non-numeric values and unknown bindings' {
            Invoke-RestoreBackup @{
                NicProps    = @(
                    @{ Adapter = 'a'; Guid = ''; Keyword = '*RSS'; Value = '0' }
                    @{ Adapter = 'a'; Guid = ''; Keyword = 'NetworkAddress'; Value = '1' }
                    @{ Adapter = 'a'; Guid = ''; Keyword = '*EEE'; Value = '1; calc' }
                )
                NicBindings = @(@{ Adapter = 'a'; Guid = ''; ComponentID = 'ms_server' }, @{ Adapter = 'a'; Guid = ''; ComponentID = 'evil_filter' })
            }
            Should -Invoke Set-NetAdapterAdvancedProperty -ModuleName CSFPSOS -Times 1 -Exactly
            Should -Invoke Set-NetAdapterAdvancedProperty -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $RegistryKeyword -eq '*RSS' }
            Should -Invoke Enable-NetAdapterBinding -ModuleName CSFPSOS -Times 1 -Exactly
        }
        It 'returns only the entries that Windows refused' {
            Mock Set-ItemProperty -ModuleName CSFPSOS { throw 'Access denied' }
            Mock New-ItemProperty -ModuleName CSFPSOS { }
            $left = Invoke-RestoreBackup @{
                Registry = @{ Path = 'HKLM:\SOFTWARE\CsFpsOsTest'; Name = 'Sample'; Existed = $true; Kind = 'DWord'; Value = 1 }
                Services = @{ Name = 'CsFpsOsTestSvc'; Start = 3; UserTemplate = $false; UserServiceFlags = $null }
            }
            @($left.Registry).Count | Should -Be 0
            @($left.Services).Count | Should -Be 1
            $left.Services[0].Start | Should -Be 3
        }
        It 'does not keep entries whose service or adapter is gone' {
            Mock Test-Path -ModuleName CSFPSOS { $false }
            Mock Set-NetAdapterAdvancedProperty -ModuleName CSFPSOS { Write-Error 'No adapter' -Category ObjectNotFound -ErrorAction Stop }
            Invoke-RestoreBackup @{
                Services = @{ Name = 'CsFpsOsTestSvc'; Start = 3; UserTemplate = $false; UserServiceFlags = $null }
                NicProps = @{ Adapter = 'a'; Guid = ''; Keyword = '*RSS'; Value = '0' }
            } | Should -BeNullOrEmpty
        }
        It 'removes only its own QoS policy' {
            Invoke-RestoreBackup @{ QosPolicies = @('Company VoIP', 'CS-FPS-OS CS2') }
            Should -Invoke Remove-NetQosPolicy -ModuleName CSFPSOS -Times 1 -Exactly
            Should -Invoke Remove-NetQosPolicy -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { "$Name" -eq 'CS-FPS-OS CS2' }
        }
    }
}
