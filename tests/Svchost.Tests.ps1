# svchost grouping and process count. Run: Invoke-Pester .\tests

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src\CSFPSOS.psm1') -Force -DisableNameChecking
}

Describe 'svchost count' {
    BeforeAll {
        InModuleScope CSFPSOS {
            function script:New-Svc([string]$Name, [int]$Id, [string]$HostKey = 'netsvcs', [switch]$Own, [switch]$NoSplit) {
                [pscustomobject]@{ Name = $Name; ProcessId = $Id; Own = [bool]$Own; NoSplit = [bool]$NoSplit; Host = $HostKey }
            }
        }
    }
    It 'split services: counts them and what is left with grouping' {
        InModuleScope CSFPSOS {
            $c = Measure-CsSvchost @((New-Svc 'a' 1), (New-Svc 'b' 2), (New-Svc 'c' 3), (New-Svc 'd' 4 'other'))
            $c.Now | Should -Be 4; $c.Grouped | Should -Be 2; $c.Split | Should -BeTrue
        }
    }
    It 'grouped services: not split' {
        InModuleScope CSFPSOS {
            $c = Measure-CsSvchost @((New-Svc 'a' 1), (New-Svc 'b' 1), (New-Svc 'c' 1), (New-Svc 'd' 4 'other'))
            $c.Now | Should -Be 2; $c.Grouped | Should -Be 2; $c.Split | Should -BeFalse
        }
    }
    It 'never expects services with a process of their own to share' {
        InModuleScope CSFPSOS { (Measure-CsSvchost @((New-Svc 'a' 1 -Own), (New-Svc 'b' 2 -Own), (New-Svc 'c' 3))).Grouped | Should -Be 3 }
    }
    It 'does not take services that Windows always shares as proof of grouping' {
        InModuleScope CSFPSOS { (Measure-CsSvchost @((New-Svc 'RpcSs' 1 'rpcss' -NoSplit), (New-Svc 'RpcEptMapper' 1 'rpcss' -NoSplit))).Split | Should -BeNullOrEmpty }
    }
    It 'handles an empty list' {
        InModuleScope CSFPSOS { $c = Measure-CsSvchost @(); $c.Now | Should -Be 0; $c.Split | Should -BeNullOrEmpty }
    }
    It 'reads this PC: grouping never needs more processes than now' {
        InModuleScope CSFPSOS { $c = Measure-CsSvchost (Get-CsSvchostServices); $c.Now | Should -BeGreaterThan 0; $c.Grouped | Should -BeLessOrEqual $c.Now }
    }
}

Describe 'svchost grouping check' {
    It 'threshold <Value> with 16 GB is <Expected>' -ForEach @(
        @{ Value = $null; Expected = $false }
        @{ Value = 3670016; Expected = $false }    # Windows default, 3.5 GB
        @{ Value = -1; Expected = $true }          # 0xFFFFFFFF as the registry returns it
        @{ Value = 4294967295; Expected = $true }
        @{ Value = 33554432; Expected = $true }
    ) {
        InModuleScope CSFPSOS -Parameters $_ { Test-CsGroupingSet $Value 16561496 | Should -Be $Expected }
    }
    It 'set <Set>, running split <Split>: <Status>' -ForEach @(
        @{ Set = $true; Split = $true; Status = 'warn'; Text = 'Choose Restart' }
        @{ Set = $true; Split = $false; Status = 'ok'; Text = 'on: 60' }
        @{ Set = $false; Split = $true; Status = 'skip'; Text = 'about 25 with grouping' }
        @{ Set = $false; Split = $false; Status = 'skip'; Text = 'next restart' }
        @{ Set = $true; Split = $null; Status = 'skip'; Text = 'not readable' }
    ) {
        InModuleScope CSFPSOS -Parameters $_ {
            $c = Get-CsSvchostCheck $Set ([pscustomobject]@{ Now = 60; Grouped = 25; Split = $Split })
            $c.Status | Should -Be $Status; $c.Detail | Should -Match $Text
        }
    }
}

Describe 'Process kinds' {
    It '<Name> (<Path>) is <Kind>' -ForEach @(
        @{ Name = 'svchost.exe'; Path = 'C:\Windows\System32\svchost.exe'; Kind = 'Svchost' }
        @{ Name = 'dwm.exe'; Path = 'C:\WINDOWS\system32\dwm.exe'; Kind = 'Windows' }
        @{ Name = 'csrss.exe'; Path = $null; Kind = 'Windows' }
        @{ Name = 'NVDisplay.Container.exe'; Path = 'C:\Windows\System32\DriverStore\FileRepository\nv\NVDisplay.Container.exe'; Kind = 'Other' }
        @{ Name = 'steam.exe'; Path = 'C:\Program Files (x86)\Steam\steam.exe'; Kind = 'Other' }
        @{ Name = 'secret.exe'; Path = ''; Kind = 'Unknown' }
    ) {
        InModuleScope CSFPSOS -Parameters $_ { Get-CsProcessKind $Name $Path 'C:\Windows' | Should -Be $Kind }
    }
    It 'adds up to the number of processes and names each program once' {
        InModuleScope CSFPSOS {
            $m = Get-CsProcessMix @(
                [pscustomobject]@{ Name = 'steam.exe'; ExecutablePath = 'C:\Steam\steam.exe' }
                [pscustomobject]@{ Name = 'helper.exe'; ExecutablePath = 'C:\Steam\helper.exe' }
                [pscustomobject]@{ Name = 'helper.exe'; ExecutablePath = 'C:\Steam\helper.exe' }
                [pscustomobject]@{ Name = 'System'; ExecutablePath = $null })
            $m.Svchost + $m.Windows + $m.Other + $m.Unknown | Should -Be 4
            $m.OtherNames | Should -Be @('helper x2', 'steam')
        }
    }
}

Describe 'Svchost step' {
    It 'plans the grouping value and nothing else' {
        InModuleScope CSFPSOS {
            Mock Get-CsRegState { @{ Existed = $true; Kind = 'DWord'; Value = 3670016 } }
            Mock Get-CsSvchostServices { }
            $c = @(Step-Svchost (Get-CsProfile) @{} 6>$null)
            $c.Count | Should -Be 1
            $c[0].Entry.Name | Should -Be 'SvcHostSplitThresholdInKB'
        }
    }
    It 'is not part of Apply ALL without -Extended' {
        Get-Content (Join-Path $root 'scripts\All.ps1') -Raw | Should -Not -Match "'Svchost'"
    }
}
