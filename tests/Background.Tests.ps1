# Background programs: what is offered, what stays, and what Restore accepts. Run: Invoke-Pester .\tests
# Nothing here changes the PC: every write is mocked.

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src\CSFPSOS.psm1') -Force -DisableNameChecking
}

Describe 'Program in a command' {
    It '<Command> is <Exe>' -ForEach @(
        @{ Command = '"C:\Program Files\A b\c.exe" --run x.exe'; Exe = 'C:\Program Files\A b\c.exe' }
        @{ Command = 'C:\Program Files\A b\c.exe -service'; Exe = 'C:\Program Files\A b\c.exe' }
        @{ Command = 'C:\Program Files\A\C.EXE'; Exe = 'C:\Program Files\A\C.EXE' }
        @{ Command = '\SystemRoot\System32\x.exe'; Exe = "$env:SystemRoot\System32\x.exe" }
        @{ Command = '\??\C:\A\x.exe'; Exe = 'C:\A\x.exe' }
        @{ Command = '%SystemRoot%\system32\svchost.exe -k netsvcs'; Exe = "$env:SystemRoot\system32\svchost.exe" }
        @{ Command = 'system32\x.exe'; Exe = "$env:SystemRoot\system32\x.exe" }
        @{ Command = ''; Exe = '' }
    ) {
        InModuleScope CSFPSOS -Parameters $_ { Get-CsCommandExe $Command | Should -Be $Exe }
    }
}

Describe 'What stays' {
    It '<Name> stays (<Culture>)' -ForEach @(foreach ($c in 'en-US', 'tr-TR') {
            foreach ($s in @(
                    @('FACEITService', 'FACEIT Service', 'C:\Program Files\FACEIT AC\faceitservice.exe'), @('Steam Client Service', 'Steam Client Service', 'C:\Program Files (x86)\Common Files\Steam\steamservice.exe'),
                    @('vgc', 'vgc', 'C:\Program Files\Riot Vanguard\vgc.exe'), @('EasyAntiCheat_EOS', 'Easy Anti-Cheat', 'C:\X\EasyAntiCheat_EOS.exe'), @('BEService', 'BattlEye Service', 'C:\X\BEService.exe'),
                    @('NvContainerLocalSystem', 'NVIDIA LocalSystem Container', 'C:\Program Files\NVIDIA Corporation\NvContainer\nvcontainer.exe'), @('AMD Crash Defender Service', 'AMD Crash Defender', 'C:\X\amdfendrsr.exe'),
                    @('Foo', 'Foo', 'C:\Windows\System32\DriverStore\FileRepository\foo\foo.exe'), @('edgeupdate', 'Edge Update', 'C:\X\MicrosoftEdgeUpdate.exe'), @('GoogleUpdaterService1', 'Google Updater', 'C:\X\updater.exe'),
                    @('MBAMService', 'Malwarebytes Service', 'C:\X\MBAMService.exe'), @('WinDefend', 'Defender', 'C:\X\MsMpEng.exe'))) { @{ Culture = $c; Name = $s[0]; Text = $s[1]; Exe = $s[2] } }
        }) {
        InModuleScope CSFPSOS -Parameters $_ {
            $old = [Threading.Thread]::CurrentThread.CurrentCulture
            try {
                [Threading.Thread]::CurrentThread.CurrentCulture = $Culture
                Get-CsBackgroundKeep $Name $Text $Exe (Get-CsProfile) | Should -Not -BeNullOrEmpty
            } finally { [Threading.Thread]::CurrentThread.CurrentCulture = $old }
        }
    }
    It '<Name> may go' -ForEach @(
        @{ Name = 'AnyDesk'; Exe = 'C:\Program Files (x86)\AnyDesk\AnyDesk.exe' }
        @{ Name = 'Discord'; Exe = 'C:\Users\Nvidia\AppData\Local\Discord\Update.exe' }   # the name of the user keeps nothing
        @{ Name = 'Steam'; Exe = 'C:\Program Files (x86)\Steam\steam.exe' }               # only its start at sign-in
        @{ Name = 'logi_lamparray_service'; Exe = 'C:\Program Files\Logi\LampArray\logi_lamparray_service.exe' }
    ) {
        InModuleScope CSFPSOS -Parameters $_ { Get-CsBackgroundKeep $Name $Name $Exe (Get-CsProfile) | Should -BeNullOrEmpty }
    }
}

Describe 'Numbers from the list' {
    It '"<Text>" is <Expected>' -ForEach @(
        @{ Text = '1'; Expected = @(1) }, @{ Text = ' 3, 1 5-7 '; Expected = @(1, 3, 5, 6, 7) }, @{ Text = '2 2 1-2'; Expected = @(1, 2) }
    ) {
        InModuleScope CSFPSOS -Parameters $_ { ConvertFrom-CsSelection $Text 7 | Should -Be $Expected }
    }
    It 'refuses "<_>"' -ForEach '0', '8', '5-9', '3-1', 'all', '1,x', '-1', '1.5' {
        InModuleScope CSFPSOS -Parameters @{ T = $_ } { { ConvertFrom-CsSelection $T 7 } | Should -Throw }
    }
    It 'gives the keys behind the numbers' {
        Select-CsBackground '1,3' @('Service:a', 'Service:b', 'Startup:c') | Should -Be @('Service:a', 'Startup:c')
    }
}

Describe 'Background step' {
    BeforeEach {
        InModuleScope CSFPSOS {
            Mock Get-CimInstance -ParameterFilter { $ClassName -eq 'Win32_Service' } {
                [pscustomobject]@{ Name = 'AnyDesk'; DisplayName = 'AnyDesk Service'; PathName = '"C:\Program Files\AnyDesk\AnyDesk.exe" --service'; ProcessId = 10 }
                [pscustomobject]@{ Name = 'Spotify'; DisplayName = 'Spotify helper'; PathName = 'C:\Program Files\Sp\sp.exe'; ProcessId = 0 }
                [pscustomobject]@{ Name = 'FACEITService'; DisplayName = 'FACEIT'; PathName = 'C:\Program Files\FACEIT AC\faceitservice.exe'; ProcessId = 11 }
                [pscustomobject]@{ Name = 'Schedule'; DisplayName = 'Task Scheduler'; PathName = "$env:SystemRoot\system32\svchost.exe -k netsvcs"; ProcessId = 12 }
            }
            Mock Get-CsStartupEntries {
                [pscustomobject]@{ Name = 'Spotify'; Target = 'C:\Users\a\AppData\Roaming\Spotify\Spotify.exe'; Approved = 'HKCU:\x'; Off = $false }
                [pscustomobject]@{ Name = 'Already'; Target = 'C:\X\y.exe'; Approved = 'HKCU:\x'; Off = $true }
            }
            Mock Get-CsStoreStartupTasks { [pscustomobject]@{ Name = 'Chat.App (Start)'; Path = 'HKCU:\y' } }
            Mock Get-CsRegState { @{ Existed = $false; Kind = $null; Value = $null } }
            Mock Write-Host { }
        }
    }
    It 'changes nothing unless something is named' {
        InModuleScope CSFPSOS {
            @(Step-Background (Get-CsProfile) @{}).Count | Should -Be 0
            @(Step-Background (Get-CsProfile) @{ Off = $null }).Count | Should -Be 0
        }
    }
    It 'switches off what is named, also as one text' {
        InModuleScope CSFPSOS {
            $c = @(Step-Background (Get-CsProfile) @{ Off = @('anydesk, Chat.App (Start)') })
            @($c | ForEach-Object { $_.List }) | Should -Be @('OtherServices', 'Registry')
            $c[0].Entry.Name | Should -Be 'AnyDesk'; $c[0].Entry.Start | Should -Be 2
            $c[1].Entry.Name | Should -Be 'State'; $c[1].New.Value | Should -Be 1
        }
    }
    It 'takes a name for everything that has it, a key for that entry only, and each only once' {
        InModuleScope CSFPSOS {
            @(Step-Background (Get-CsProfile) @{ Off = @('Spotify', 'spotify') }).Count | Should -Be 2
            $c = @(Step-Background (Get-CsProfile) @{ Off = @('Startup:Spotify') })
            $c.Count | Should -Be 1; $c[0].List | Should -Be 'Registry'
        }
    }
    It 'refuses FACEIT, Windows services and unknown names' {
        InModuleScope CSFPSOS { @(Step-Background (Get-CsProfile) @{ Off = @('FACEITService', 'Schedule', 'Nope', 'Already') }).Count | Should -Be 0 }
    }
    It 'is never part of Apply' {
        Get-Content (Join-Path $root 'scripts\All.ps1') -Raw | Should -Not -Match 'Background'
    }
    It 'sets the service to disabled, and Restore sets it back to automatic' {
        InModuleScope CSFPSOS {
            Mock Set-CsServiceStartValue { }
            Mock Test-Path { $true }
            Mock Get-CsRegValue { 4 }
            $c = @(Step-Background (Get-CsProfile) @{ Off = 'AnyDesk' })[0]
            Invoke-CsChange $c
            Should -Invoke Set-CsServiceStartValue -Times 1 -Exactly -ParameterFilter { $Name -eq 'AnyDesk' -and $Start -eq 4 }
            Restore-CsEntry 'OtherServices' $c.Entry | Should -Be 'Done'
            Should -Invoke Set-CsServiceStartValue -Times 1 -Exactly -ParameterFilter { $Name -eq 'AnyDesk' -and $Start -eq 2 }
        }
    }
}

Describe 'Restore of other services' {
    It 'rejects <Why>' -ForEach @(
        @{ Why = 'a protected service'; Name = 'WinDefend'; Start = 2 }
        @{ Why = 'a Windows service'; Name = 'Spooler'; Start = 2 }
        @{ Why = 'a start type this step never records'; Name = 'CsFpsOsGone'; Start = 4 }
        @{ Why = 'a boot driver start'; Name = 'CsFpsOsGone'; Start = 0 }
        @{ Why = 'a path as name'; Name = '..\Control\Lsa'; Start = 2 }
        @{ Why = 'an empty name'; Name = ''; Start = 2 }
    ) {
        InModuleScope CSFPSOS -Parameters $_ {
            $p = Get-CsProfile
            Test-CsRestoreEntry 'OtherServices' ([pscustomobject]@{ Name = $Name; Start = $Start }) (Get-CsRestoreAllowList $p) $p | Should -BeFalse
        }
    }
    It 'accepts a service of other software, and one that was uninstalled since' {
        InModuleScope CSFPSOS {
            $p = Get-CsProfile; $allow = Get-CsRestoreAllowList $p
            $gone = [pscustomobject]@{ Name = 'CsFpsOsGone'; Start = 2 }
            Test-CsRestoreEntry 'OtherServices' $gone $allow $p | Should -BeTrue
            Restore-CsEntry 'OtherServices' $gone | Should -Be 'Gone'
            Mock Get-CsRegValue { '"C:\Program Files\AnyDesk\AnyDesk.exe" --service' }
            Test-CsRestoreEntry 'OtherServices' ([pscustomobject]@{ Name = 'AnyDesk'; Start = 2 }) $allow $p | Should -BeTrue
        }
    }
    It 'is left alone by -Retired' {
        InModuleScope CSFPSOS { $p = Get-CsProfile; Test-CsRestoreEntry 'OtherServices' ([pscustomobject]@{ Name = 'CsFpsOsGone'; Start = 2 }) (Get-CsRetiredAllowList $p) $p | Should -BeFalse }
    }
}

Describe 'Use of processes' {
    It 'adds up memory and processor time' {
        InModuleScope CSFPSOS {
            $u = Measure-CsUse @([pscustomobject]@{ MB = 10.0; Cpu = 5.0; Age = 100.0 }, [pscustomobject]@{ MB = 20.0; Cpu = 5.0; Age = 50.0 })
            $u.Count | Should -Be 2; $u.MB | Should -Be 30; $u.Cpu | Should -Be 10
            (Measure-CsUse @()).Count | Should -Be 0
        }
    }
    It 'counts the folder of a startup program, never the whole of Program Files or Windows' {
        InModuleScope CSFPSOS {
            $all = @([pscustomobject]@{ Path = 'C:\Apps\Discord\app-1\Discord.exe' }, [pscustomobject]@{ Path = 'C:\Apps\DiscordX\x.exe' }, [pscustomobject]@{ Path = "$env:ProgramFiles\A\a.exe" }, [pscustomobject]@{ Path = '' })
            @(Get-CsFolderProcesses 'C:\Apps\Discord\Update.exe' $all).Count | Should -Be 1
            @(Get-CsFolderProcesses "$env:ProgramFiles\x.exe" $all).Count | Should -Be 0
            @(Get-CsFolderProcesses "$env:SystemRoot\System32\rundll32.exe" $all).Count | Should -Be 0
            @(Get-CsFolderProcesses '' $all).Count | Should -Be 0
        }
    }
}
