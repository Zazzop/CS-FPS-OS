# CS-FPS-OS connection test: is lag caused at home, by the provider, or on the way to the CS2 servers?
#  * Pings the router, 1.1.1.1 (Cloudflare) and the three nearest Valve relays at the same time. Changes nothing.
#  * The relays come from Valve's public list, so it works in every region and there are no addresses to maintain.
#  * What leaves the PC: pings, and one download of that list from api.steampowered.com.

$script:RelayList = 'https://api.steampowered.com/ISteamApps/GetSDRConfig/v1/?appid=730'

# One relay per location. The property is called Ip, because every array has a method called Address. The list comes from the internet: only real IPv4 addresses are used.
function Get-CsRelays($Config) {
    if (-not $Config -or -not $Config.pops) { return }
    foreach ($p in $Config.pops.PSObject.Properties) {
        $ip = "$(@(Get-CsProp $p.Value 'relays' | Where-Object { $_ } | ForEach-Object { $_.ipv4 })[0])"
        $parsed = $null
        if ($ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$' -or -not [Net.IPAddress]::TryParse($ip, [ref]$parsed)) { continue }
        $name = ("$(Get-CsProp $p.Value 'desc')" -replace '[^\p{L}\p{N} .,()\-]', '')
        [pscustomobject]@{ Name = $(if ($name) { $name } else { $p.Name }); Ip = $ip }
    }
}

# One ping to every address at once. Returns milliseconds in the same order, -1 for no answer.
function Send-CsPings([string[]]$Addresses, [int]$TimeoutMs = 1000) {
    $pings = @($Addresses | ForEach-Object { New-Object Net.NetworkInformation.Ping })
    try {
        $tasks = [Threading.Tasks.Task[]]@(for ($i = 0; $i -lt $pings.Count; $i++) { $pings[$i].SendPingAsync($Addresses[$i], $TimeoutMs) })
        try { [void][Threading.Tasks.Task]::WaitAll($tasks, $TimeoutMs + 1000) } catch { Write-Verbose $_.Exception.Message }
        foreach ($t in $tasks) {
            if ($t.Status -eq 'RanToCompletion' -and "$($t.Result.Status)" -eq 'Success') { [int]$t.Result.RoundtripTime } else { -1 }
        }
    } finally { foreach ($p in $pings) { $p.Dispose() } }
}

function Get-CsPingStats([int[]]$Times) {
    $good = @($Times | Where-Object { $_ -ge 0 })
    $jitter = 0.0
    if ($good.Count -gt 1) { $jitter = (1..($good.Count - 1) | ForEach-Object { [math]::Abs($good[$_] - $good[$_ - 1]) } | Measure-Object -Average).Average }
    [pscustomobject]@{
        Answers = $good.Count
        Average = $(if ($good.Count) { [math]::Round(($good | Measure-Object -Average).Average, 1) } else { $null })
        Worst   = $(if ($good.Count) { ($good | Measure-Object -Maximum).Maximum } else { $null })
        Jitter  = [math]::Round($jitter, 1)
        LossPct = $(if ($Times.Count) { [math]::Round(100.0 * ($Times.Count - $good.Count) / $Times.Count, 1) } else { 0 })
    }
}

# No answer at all means that the address ignores pings, not that everything is lost.
function Test-CsPingBad($Stats, [double]$Jitter) { [bool]($Stats -and $Stats.Answers -and ($Stats.LossPct -ge 2 -or $Stats.Jitter -ge $Jitter)) }

function Get-CsConnectionVerdict($Router, $Internet, $Relays, [bool]$Wireless) {
    $answering = @($Relays | Where-Object { $_ -and $_.Answers })
    $bad = @($answering | Where-Object { Test-CsPingBad $_ 10 })
    $netBad = Test-CsPingBad $Internet 10
    $reached = ($Internet -and $Internet.Answers) -or $answering.Count
    if (-not $reached) { return New-CsCheck 'Connection' 'fail' 'no answer from the internet. Offline, or a firewall or VPN blocks pings' }
    # Many routers answer pings slowly while they forward game traffic perfectly. So the router is only blamed when what is behind it suffers too.
    if ((Test-CsPingBad $Router 5) -and ($netBad -or $bad.Count)) {
        return New-CsCheck 'Connection' 'warn' "the trouble starts at home, between this PC and the router. $(if ($Wireless) { 'Use a cable; if that is impossible, 5 or 6 GHz Wi-Fi close to the router' } else { 'Try another cable and another port of the router' })"
    }
    if ($netBad) { return New-CsCheck 'Connection' 'warn' 'home is fine, the line of the provider is not. Test again with nobody else online: if it is clean then, the line is full (turn on SQM in the router), if not, call the provider' }
    if ($answering.Count -and $bad.Count -eq $answering.Count) { return New-CsCheck 'Connection' 'warn' 'home and provider are fine, the way to the CS2 servers is not. Usually temporary: test again later' }
    New-CsCheck 'Connection' 'ok' "clean$(if ($bad.Count) { '. One CS2 location is worse than the others, Steam picks another one' })$(if ($Wireless) { '. On Wi-Fi: a cable stays steadier' }). Stutter in the game then has another cause"
}

function Test-CsConnection {
    <# Pings router, internet and the nearest CS2 relays for about 20 seconds and says where lag comes from. #>
    [CmdletBinding()] param([ValidateRange(5, 1000)][int]$Rounds = 100)
    Write-Step 'Connection test (close downloads and streams first; changes nothing)'
    $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Where-Object { $_.NextHop -ne '0.0.0.0' } |
        Sort-Object { $_.RouteMetric + $_.InterfaceMetric } | Select-Object -First 1
    $wireless = $false
    if ($route) {
        $nic = Get-NetAdapter -InterfaceIndex $route.InterfaceIndex -ErrorAction SilentlyContinue
        $wireless = [bool]($nic -and (Test-CsWireless $nic))
    }
    $targets = @(
        if ($route) { [pscustomobject]@{ Kind = 'Router'; Name = "Router ($(if ($wireless) { 'Wi-Fi' } else { 'cable' }))"; Ip = $route.NextHop } }
        [pscustomobject]@{ Kind = 'Internet'; Name = 'Internet (1.1.1.1)'; Ip = '1.1.1.1' }
    )
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $relays = @(Get-CsRelays (Invoke-RestMethod $script:RelayList -TimeoutSec 8 -UseBasicParsing -ErrorAction Stop))
        if ($relays.Count) {
            $a = @(Send-CsPings $relays.Ip); $b = @(Send-CsPings $relays.Ip)
            $near = @(for ($i = 0; $i -lt $relays.Count; $i++) {
                    $ms = @($a[$i], $b[$i] | Where-Object { $_ -ge 0 } | Sort-Object)
                    if ($ms.Count) { [pscustomobject]@{ Kind = 'Relay'; Name = "CS2: $($relays[$i].Name)"; Ip = $relays[$i].Ip; Ms = $ms[0] } }
                }) | Sort-Object Ms | Select-Object -First 3
            $targets += @($near)
        }
        if (-not @($targets | Where-Object Kind -eq 'Relay').Count) { Write-Skip 'CS2 relays: none answers pings' }
    } catch { Write-Skip "CS2 relays: Valve's list could not be read ($(Get-CsErrorText $_))" }

    $times = @{}; foreach ($t in $targets) { $times[$t.Ip] = New-Object System.Collections.ArrayList }
    for ($r = 0; $r -lt $Rounds; $r++) {
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $ms = @(Send-CsPings $targets.Ip)
        for ($i = 0; $i -lt $targets.Count; $i++) { [void]$times[$targets[$i].Ip].Add($ms[$i]) }
        Write-Progress -Activity 'Connection test' -PercentComplete (100 * ($r + 1) / $Rounds)
        $rest = 200 - $clock.ElapsedMilliseconds
        if ($rest -gt 0) { Start-Sleep -Milliseconds $rest }
    }
    Write-Progress -Activity 'Connection test' -Completed

    Write-Host ('  {0,-40} {1,8} {2,8} {3,8} {4,8}' -f '', 'average', 'worst', 'jitter', 'loss')
    foreach ($t in $targets) {
        $s = Get-CsPingStats ([int[]]$times[$t.Ip].ToArray())
        $t | Add-Member -NotePropertyName Stats -NotePropertyValue $s
        if ($s.Answers) { Write-Host ('  {0,-40} {1,5} ms {2,5} ms {3,5} ms {4,6} %' -f $t.Name, $s.Average, $s.Worst, $s.Jitter, $s.LossPct) }
        else { Write-Host ('  {0,-40} does not answer pings' -f $t.Name) -ForegroundColor DarkGray }
    }
    $get = { param($Kind) @($targets | Where-Object Kind -eq $Kind | ForEach-Object { $_.Stats }) }
    Write-Host ''
    Show-CsCheck (Get-CsConnectionVerdict @(& $get 'Router')[0] @(& $get 'Internet')[0] @(& $get 'Relay') $wireless)
    Write-Host '  Your ping in a match depends on the server Steam picks, not only on the nearest one.' -ForegroundColor DarkGray
}
