# Performance checks and connection test. No network access here. Run: Invoke-Pester .\tests

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src\CSFPSOS.psm1') -Force -DisableNameChecking
    InModuleScope CSFPSOS {
        function script:New-Ram([int]$Now, [int]$Rated, [string]$Part = '', [int]$Type = 26) {
            [pscustomobject]@{ Capacity = 16GB; Speed = $Rated; ConfiguredClockSpeed = $Now; SMBIOSMemoryType = $Type; PartNumber = $Part }
        }
        function script:New-Stats([double]$Loss = 0, [double]$Jitter = 1, [int]$Answers = 100) { [pscustomobject]@{ Answers = $Answers; Average = 20; Worst = 30; Jitter = $Jitter; LossPct = $Loss } }
    }
}

Describe 'Memory checks' {
    It 'reads <Mt> MT/s from <Part>' -ForEach @(
        @{ Part = 'F4-3600C16-16GTZNC'; Reported = 2133; Mt = 3600 }
        @{ Part = 'CMK32GX4M2E3200C16'; Reported = 2133; Mt = 3200 }
        @{ Part = 'KF436C18BBK2/32'; Reported = 2400; Mt = 3600 }
        @{ Part = 'M471A2K43DB1-CWE'; Reported = 3200; Mt = 3200 }
        @{ Part = ''; Reported = 0; Mt = 0 }
    ) { InModuleScope CSFPSOS -Parameters $_ { Get-CsRatedMemorySpeed $Part $Reported | Should -Be $Mt } }
    It '<Now> of <Rated> MT/s (type <Type>, laptop <Laptop>) is <Expected>' -ForEach @(
        @{ Now = 2133; Rated = 3200; Type = 26; Laptop = $false; Expected = 'warn' }
        @{ Now = 3200; Rated = 3200; Type = 26; Laptop = $false; Expected = 'ok' }
        @{ Now = 5986; Rated = 6000; Type = 34; Laptop = $false; Expected = 'ok' }
        @{ Now = 4800; Rated = 4800; Type = 34; Laptop = $false; Expected = 'skip' }
        @{ Now = 2933; Rated = 3200; Type = 26; Laptop = $true; Expected = 'ok' }
        @{ Now = 0; Rated = 0; Type = 0; Laptop = $false; Expected = 'skip' }
    ) { InModuleScope CSFPSOS -Parameters $_ { (Get-CsMemoryChecks @((New-Ram $Now $Rated '' $Type), (New-Ram $Now $Rated '' $Type)) $Laptop)[0].Status | Should -Be $Expected } }
    It 'warns about one module on a desktop only' {
        InModuleScope CSFPSOS {
            (Get-CsMemoryChecks @(New-Ram 3200 3200) $false)[1].Status | Should -Be 'warn'
            (Get-CsMemoryChecks @(New-Ram 3200 3200) $true)[1].Status | Should -Be 'skip'
        }
    }
    It 'handles a virtual machine without modules' { InModuleScope CSFPSOS { @(Get-CsMemoryChecks @() $false).Status | Should -Be 'skip' } }
}

Describe 'Other performance checks' {
    It 'finds the msconfig processor limit in any language' {
        InModuleScope CSFPSOS {
            (Get-CsBootLimitChecks "identifier   {current}`nnumproc                 8`nnx     OptIn").Status | Should -Be 'warn'
            (Get-CsBootLimitChecks "tanimlayici   {current}`nnx     OptIn").Status | Should -Be 'ok'
        }
    }
    It '<Media>, <Free> of <Total> GB free is <Expected>' -ForEach @(
        @{ Media = 'SSD'; Free = 200; Total = 1000; Expected = 'ok' }
        @{ Media = 'SSD'; Free = 12; Total = 1000; Expected = 'warn' }
        @{ Media = 'SSD'; Free = 40; Total = 1000; Expected = 'warn' }
        @{ Media = 'HDD'; Free = 500; Total = 1000; Expected = 'warn' }
        @{ Media = ''; Free = 200; Total = 1000; Expected = 'ok' }
    ) { InModuleScope CSFPSOS -Parameters $_ { (Get-CsDriveCheck 'Windows drive' $Media $Free $Total).Status | Should -Be $Expected } }
    It 'graphics driver from <Date> is <Expected>' -ForEach @(
        @{ Date = '2026-11-01'; Expected = 'ok' }; @{ Date = '2025-06-01'; Expected = 'warn' }; @{ Date = '2006-06-21'; Expected = 'warn' }
    ) {
        InModuleScope CSFPSOS -Parameters $_ {
            (Get-CsGpuDriverChecks @([pscustomobject]@{ Name = 'NVIDIA GeForce RTX 3070'; Vendor = 'NVIDIA'; DriverDate = $Date }) ([datetime]'2026-12-28')).Status | Should -Be $Expected
        }
    }
    It 'counts devices with a fault, not those switched off or unplugged' {
        InModuleScope CSFPSOS {
            Mock Get-CsDevices { foreach ($c in 0, 22, 45, 28, 43) { [pscustomobject]@{ InstanceId = "x$c"; FriendlyName = "d$c"; Class = 'x'; ConfigManagerErrorCode = $c } } }
            @(Get-CsFaultyDevices | ForEach-Object { $_.FriendlyName }) | Should -Be @('d28', 'd43')
        }
    }
    It 'does not judge a GPU without a driver date' { InModuleScope CSFPSOS { Get-CsGpuDriverChecks @([pscustomobject]@{ Name = 'x'; Vendor = 'NVIDIA'; DriverDate = '' }) | Should -BeNullOrEmpty } }
}

Describe 'Connection test' {
    It 'takes only locations with a real address from the list' {
        InModuleScope CSFPSOS {
            $c = '{"pops":{"fra":{"desc":"Frankfurt (Germany)","relays":[{"ipv4":"155.133.226.68"}]},"ctu":{"desc":"none"},"bad":{"desc":"x","relays":[{"ipv4":"evil.example"}]}}}' | ConvertFrom-Json
            $r = @(Get-CsRelays $c)
            $r.Count | Should -Be 1; $r[0].Ip | Should -Be '155.133.226.68'; $r[0].Name | Should -Be 'Frankfurt (Germany)'
            Get-CsRelays $null | Should -BeNullOrEmpty
        }
    }
    It 'pings the nearest three locations it was given' {
        InModuleScope CSFPSOS {
            $script:Pinged = New-Object System.Collections.ArrayList
            Mock Get-NetRoute { [pscustomobject]@{ NextHop = '192.0.2.1'; RouteMetric = 0; InterfaceMetric = 25; InterfaceIndex = 1 } }
            Mock Get-NetAdapter { }
            Mock Start-Sleep { }
            Mock Invoke-RestMethod { '{"pops":{"a":{"desc":"A","relays":[{"ipv4":"192.0.2.10"}]},"b":{"desc":"B","relays":[{"ipv4":"192.0.2.90"}]},"c":{"desc":"C","relays":[{"ipv4":"192.0.2.20"}]},"d":{"desc":"D","relays":[{"ipv4":"192.0.2.30"}]}}}' | ConvertFrom-Json }
            Mock Send-CsPings { [void]$script:Pinged.Add($Addresses -join ','); foreach ($a in $Addresses) { [int]($a -split '\.')[-1] } }
            $text = (Test-CsConnection -Rounds 5 6>&1 | ForEach-Object { "$_" }) -join "`n"
            $script:Pinged[0] | Should -Be '192.0.2.10,192.0.2.90,192.0.2.20,192.0.2.30'
            $script:Pinged[-1] | Should -Be '192.0.2.1,1.1.1.1,192.0.2.10,192.0.2.20,192.0.2.30'
            $text | Should -Match 'Connection: clean'
        }
    }
    It 'computes average, jitter and loss' {
        InModuleScope CSFPSOS {
            $s = Get-CsPingStats @(10, 20, -1, 10)
            $s.Average | Should -Be 13.3; $s.Jitter | Should -Be 10; $s.LossPct | Should -Be 25; $s.Worst | Should -Be 20
            (Get-CsPingStats @(-1, -1)).Answers | Should -Be 0
        }
    }
    It 'blames the right part of the way' {
        InModuleScope CSFPSOS {
            $good = New-Stats; $bad = New-Stats -Loss 5; $mute = New-Stats -Loss 100 -Answers 0
            (Get-CsConnectionVerdict $good $good @($good) $false).Status | Should -Be 'ok'
            (Get-CsConnectionVerdict $bad $bad @($bad) $true).Detail | Should -Match 'at home'
            (Get-CsConnectionVerdict $good $bad @($bad) $false).Detail | Should -Match 'provider'
            (Get-CsConnectionVerdict $good $good @($bad, $bad) $false).Detail | Should -Match 'CS2 servers'
            (Get-CsConnectionVerdict $bad $good @($good) $false).Status | Should -Be 'ok' -Because 'a router may answer pings slowly'
            (Get-CsConnectionVerdict $mute $good @($good) $false).Status | Should -Be 'ok' -Because 'a router may ignore pings'
            (Get-CsConnectionVerdict $null $good @() $false).Status | Should -Be 'ok'
            (Get-CsConnectionVerdict $mute $mute @() $false).Status | Should -Be 'fail'
        }
    }
}
