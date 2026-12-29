# CS-FPS-OS svchost grouping and process count: why Task Manager shows as many processes as it does.
#  * Windows gives almost every service its own svchost.exe on PCs with more than 3.5 GB of RAM. SvcHostSplitThresholdInKB
#    above the installed RAM puts them back together. The service manager reads it only when Windows starts.
#  * Everything here is read-only except Step-Svchost, which returns one change like every other step.

$script:SplitKey = 'HKLM:\SYSTEM\CurrentControlSet\Control'

# Running services inside svchost.exe, with what decides whether two of them can share a process.
function Get-CsSvchostServices {
    foreach ($s in @(Get-CimInstance Win32_Service -Filter "State='Running'" -ErrorAction Stop)) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Name)"
        $path = if ($s.PathName) { $s.PathName } else { "$(Get-CsRegValue $key 'ImagePath')" }   # hidden for LSM without administrator rights
        if ($path -notlike '*\svchost.exe*' -or -not $s.ProcessId) { continue }
        # Per-user services end in the ID of the sign-in; services of two users never share a process.
        $session = if ($s.Name -match '_([0-9a-f]{4,})$') { $Matches[1] } else { '' }
        [pscustomobject]@{
            Name      = $s.Name
            ProcessId = $s.ProcessId
            Own       = [bool]([int](Get-CsRegValue $key 'Type') -band 0x10)   # SERVICE_WIN32_OWN_PROCESS: never shared
            NoSplit   = (Get-CsRegValue $key 'SvcHostSplitDisable') -eq 1      # shared even when Windows splits the others
            Host      = "$path|$($s.StartName)|$(Get-CsRegValue $key 'LaunchProtected')|$session".ToLowerInvariant()
        }
    }
}

function Measure-CsSvchost($Services) {
    <#
      Now:     svchost.exe processes that host a service.
      Grouped: how many the same services need when they share. An estimate: other services may run after a restart.
      Split:   Windows runs them apart at the moment. $null when there is nothing to tell it from.
    #>
    $all = @($Services | Where-Object { $_ })
    $shared = @($all | Where-Object { -not $_.Own })
    $tell = @($shared | Where-Object { -not $_.NoSplit } | Group-Object Host | Where-Object Count -gt 1 | ForEach-Object { $_.Group })
    $hosts = @($tell | ForEach-Object { $_.ProcessId } | Sort-Object -Unique).Count
    [pscustomobject]@{
        Now     = @($all | ForEach-Object { $_.ProcessId } | Sort-Object -Unique).Count
        Grouped = ($all.Count - $shared.Count) + @($shared | ForEach-Object { $_.Host } | Sort-Object -Unique).Count
        Split   = $(if ($tell.Count) { $hosts * 2 -gt $tell.Count } else { $null })
    }
}

# True when the threshold is above the installed RAM. The registry returns 0xFFFFFFFF as -1.
function Test-CsGroupingSet($Value, [double]$RamKB) {
    if ($Value -isnot [int] -and $Value -isnot [long]) { return $false }   # missing, or text from another tool
    $n = [double]$Value
    if ($n -lt 0) { $n += 4294967296 }
    $n -gt $RamKB
}

function Get-CsSvchostCheck([bool]$Set, $Count) {
    $name = 'svchost grouping'
    if ($null -eq $Count -or $null -eq $Count.Split) { return New-CsCheck $name 'skip' 'services not readable' }
    if ($Set -and $Count.Split) {
        return New-CsCheck $name 'warn' "set, but not active yet ($($Count.Now) svchost.exe, about $($Count.Grouped) when active). Choose Restart: Shut down is not enough when Fast Startup is on"
    }
    if ($Set) { return New-CsCheck $name 'ok' "on: $($Count.Now) svchost.exe" }
    if ($Count.Split) { return New-CsCheck $name 'skip' "off, the Windows default: $($Count.Now) svchost.exe, about $($Count.Grouped) with grouping ([1] Apply in the menu, or scripts\Svchost.ps1)" }
    New-CsCheck $name 'skip' 'off after the next restart'
}

# Windows hides the path of protected processes, even from an administrator.
$script:CoreProcesses = @('System Idle Process', 'System', 'Registry', 'Memory Compression', 'Secure System', 'smss.exe', 'csrss.exe', 'wininit.exe',
    'winlogon.exe', 'services.exe', 'lsass.exe', 'LsaIso.exe', 'NgcIso.exe', 'MsMpEng.exe', 'NisSrv.exe', 'MpDefenderCoreService.exe', 'SecurityHealthService.exe', 'SgrmBroker.exe', 'vmmem',
    'DefenderSessionHelper.exe', 'DefenderAiPlatformHost.exe')

function Get-CsProcessKind([string]$Name, [string]$Path, [string]$Windows = $env:SystemRoot) {
    if ($Name -eq 'svchost.exe') { return 'Svchost' }
    if (-not $Path) { if ($script:CoreProcesses -contains $Name) { return 'Windows' } else { return 'Unknown' } }
    $in = { param($Folder) $Path.StartsWith("$Folder\", [StringComparison]::OrdinalIgnoreCase) }
    if (& $in "$Windows\System32\DriverStore") { return 'Other' }   # driver packages bring their own programs
    if ((& $in $Windows) -or (& $in "$env:ProgramData\Microsoft\Windows Defender") -or (& $in "$env:ProgramFiles\Windows Defender")) { return 'Windows' }
    'Other'
}

function Get-CsProcessMix($Processes) {
    <# Splits the process count into what CS-FPS-OS can lower (services) and what it cannot (drivers and apps). #>
    $rows = @($Processes | ForEach-Object { [pscustomobject]@{ Name = "$($_.Name)"; Kind = Get-CsProcessKind $_.Name $_.ExecutablePath } })
    $other = @($rows | Where-Object Kind -eq 'Other' | Group-Object Name | Sort-Object @{ Expression = 'Count'; Descending = $true }, Name)
    [pscustomobject]@{
        Svchost = @($rows | Where-Object Kind -eq 'Svchost').Count
        Windows = @($rows | Where-Object Kind -eq 'Windows').Count
        Other   = @($rows | Where-Object Kind -eq 'Other').Count
        Unknown = @($rows | Where-Object Kind -eq 'Unknown').Count
        OtherNames = @($other | ForEach-Object { $n = $_.Name -replace '\.exe$', ''; if ($_.Count -gt 1) { "$n x$($_.Count)" } else { $n } })
    }
}

function Step-Svchost($P, $O) {
    Write-Step 'svchost grouping: services share processes again (fewer processes, less isolation, no FPS)'
    foreach ($r in @($P.Extended.Registry | Where-Object { $_.Name -eq 'SvcHostSplitThresholdInKB' })) {
        New-CsRegChange $r.Path $r.Name $r.Kind $r.Value "$($r.Name) = 0xFFFFFFFF (services share processes)"
    }
    $count = try { Measure-CsSvchost (Get-CsSvchostServices) } catch { Write-Verbose "Services not read: $($_.Exception.Message)"; $null }
    if ($count) { Write-Host "  svchost.exe now: $($count.Now). About $($count.Grouped) with grouping, after a restart." -ForegroundColor White }
}
