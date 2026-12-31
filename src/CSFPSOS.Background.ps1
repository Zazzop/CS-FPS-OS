# CS-FPS-OS background programs: what other companies' software starts with Windows, and what it costs.
#  * Reading is all it does on its own. Step-Background changes only what the user named with -Off or picked in the list.
#  * Only programs outside the Windows folder are offered. Anti-cheat, drivers, security, VPN and updates of browsers and Office are
#    listed as kept and refused, also when named (BackgroundKeep in profile.psd1).
#  * A service that is switched off goes into its own backup list, because its name is not in the profile. Restore checks it by rules instead.

# The program in a service path or Run value: "C:\a b\c.exe" -x, C:\a b\c.exe -x, \SystemRoot\..., system32\...
function Get-CsCommandExe([string]$Command) {
    $c = [Environment]::ExpandEnvironmentVariables($Command).Trim()
    if ($c -match '^"([^"]+)"') { $c = $Matches[1] }
    else {
        $m = [regex]::Match($c, '^.+?\.exe(?=\s|$)', [Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant')
        if ($m.Success) { $c = $m.Value }
    }
    $c = $c -replace '^\\\?\?\\', '' -replace '^\\SystemRoot\\', "$env:SystemRoot\"
    if ($c -match '^system32\\') { $c = "$env:SystemRoot\$c" }
    $c
}

# Every process with its private memory (the number Task Manager shows) and processor time.
function Get-CsProcessUse {
    $private = @{}
    try { foreach ($r in Get-CimInstance Win32_PerfRawData_PerfProc_Process -Property IDProcess, WorkingSetPrivate -ErrorAction Stop) { $private[[int]$r.IDProcess] = [double]$r.WorkingSetPrivate } }
    catch { Write-Verbose "Memory counters: $($_.Exception.Message)" }
    $now = Get-Date
    foreach ($p in Get-CimInstance Win32_Process -ErrorAction Stop) {
        $id = [int]$p.ProcessId
        if (-not $id) { continue }   # idle
        [pscustomobject]@{
            Id   = $id
            Name = "$($p.Name)"
            Path = "$($p.ExecutablePath)"
            MB   = $(if ($private.ContainsKey($id)) { $private[$id] } else { [double]$p.WorkingSetSize }) / 1MB
            Cpu  = ([double]$p.KernelModeTime + [double]$p.UserModeTime) / 1e7
            Age  = $(if ($p.CreationDate) { ($now - $p.CreationDate).TotalSeconds } else { 0 })
        }
    }
}

# Sum of some processes. Cpu: average share of one core since the oldest of them started, in percent.
function Measure-CsUse($Processes) {
    $all = @($Processes | Where-Object { $_ })
    $mb = 0.0; $cpu = 0.0; $age = 0.0
    foreach ($p in $all) { $mb += $p.MB; $cpu += $p.Cpu; if ($p.Age -gt $age) { $age = $p.Age } }
    [pscustomobject]@{ Count = $all.Count; MB = $mb; Cpu = $(if ($age -gt 0) { 100 * $cpu / $age } else { 0.0 }) }
}

# All processes in the folder of a startup program or below it: Discord starts Update.exe, which starts app-1.0\Discord.exe.
function Get-CsFolderProcesses([string]$Exe, $Processes) {
    if ($Exe -notmatch '^[A-Za-z]:\\' -or (Get-CsProcessKind 'x.exe' $Exe) -ne 'Other') { return }
    $folder = $Exe.Substring(0, $Exe.LastIndexOf('\'))
    if ($folder.Length -le 2 -or $folder -in $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA, $env:APPDATA, $env:ProgramData) { return }
    $Processes | Where-Object { $_.Path.StartsWith("$folder\", [StringComparison]::OrdinalIgnoreCase) }
}

# Why something must stay: '' when the user may switch it off.
function Get-CsBackgroundKeep([string]$Name, [string]$Text, [string]$Exe, $P) {
    if ($P.Protected -contains $Name) { return 'needed by Windows or FACEIT' }
    if ($P.Retired.Services -contains $Name) { return 'updates or backups' }
    if ($Exe -like '*\DriverStore\*') { return 'driver' }
    # Without the profile folder, as for the startup apps: a user called Nvidia keeps nothing by that.
    $plain = "$Name $Text $Exe" -replace '[A-Za-z]:\\Users\\[^\\"]+\\', '\'
    foreach ($k in $P.BackgroundKeep) { if (Test-CsMatch $plain "\b(?:$($k.Match))") { return $k.Why } }
    ''
}

# Services of other software that start with Windows, startup programs, and Store apps that start at sign-in.
function Get-CsBackground($P, $Processes) {
    foreach ($s in Get-CimInstance Win32_Service -Filter "StartMode='Auto'" -ErrorAction Stop) {
        $path = if ($s.PathName) { $s.PathName } else { "$(Get-CsRegValue "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Name)" 'ImagePath')" }
        $exe = Get-CsCommandExe $path
        if ($exe -notlike '*\*' -or (Get-CsProcessKind 'x.exe' $exe) -ne 'Other') { continue }   # part of Windows, or not readable
        $use = Measure-CsUse @($Processes | Where-Object { $s.ProcessId -and $_.Id -eq $s.ProcessId })
        [pscustomobject]@{ Type = 'Service'; Name = $s.Name; Text = "$($s.DisplayName)"; Path = ''; Use = $use; Keep = Get-CsBackgroundKeep $s.Name $s.DisplayName $exe $P }
    }
    foreach ($e in Get-CsStartupEntries) {
        if ($e.Off) { continue }
        $exe = Get-CsCommandExe $e.Target
        [pscustomobject]@{ Type = 'Startup'; Name = $e.Name; Text = $e.Name; Path = $e.Approved; Use = Measure-CsUse @(Get-CsFolderProcesses $exe $Processes); Keep = Get-CsBackgroundKeep $e.Name '' $e.Target $P }
    }
    foreach ($t in Get-CsStoreStartupTasks) {
        [pscustomobject]@{ Type = 'Store'; Name = $t.Name; Text = $t.Name; Path = $t.Path; Use = Measure-CsUse @(); Keep = Get-CsBackgroundKeep $t.Name '' '' $P }
    }
}

# "1, 3 5-7" -> 1 3 5 6 7. Throws on anything else, so a typing mistake never switches something off.
function ConvertFrom-CsSelection([string]$Text, [int]$Count) {
    $picked = foreach ($part in ($Text -split '[,;\s]+' | Where-Object { $_ })) {
        if ($part -notmatch '^([0-9]{1,4})(?:-([0-9]{1,4}))?$') { throw "'$part' is not a number from the list" }
        $from = [int]$Matches[1]; $to = if ($Matches.ContainsKey(2)) { [int]$Matches[2] } else { $from }
        if ($from -lt 1 -or $to -gt $Count -or $from -gt $to) { throw "'$part' is not in the list (1 to $Count)" }
        $from..$to
    }
    @($picked | Sort-Object -Unique)
}

# The keys behind the numbers the user typed.
function Select-CsBackground([string]$Text, [string[]]$Keys) {
    foreach ($n in ConvertFrom-CsSelection $Text $Keys.Count) { $Keys[$n - 1] }
}

function Format-CsUse($Use) {
    if (-not $Use.Count) { return '      -        -' }
    [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0,4:N0} MB  {1,5:N1} %', $Use.MB, $Use.Cpu)
}

function Show-CsBackground {
    <#
      Prints what other software runs in the background. Changes nothing.
      Returns the keys of the entries that may be switched off, in the order of their numbers.
    #>
    [CmdletBinding()] param()
    $p = Get-CsProfile
    $processes = @(Get-CsProcessUse)
    $items = @(Get-CsBackground $p $processes | Sort-Object @{ Expression = { $_.Use.MB }; Descending = $true }, Name)
    $free = @($items | Where-Object { -not $_.Keep })
    $label = @{ Service = 'service'; Startup = 'startup app'; Store = 'startup app (Store)' }

    Write-Step 'Starts with Windows, and you can switch it off'
    if ($free.Count) { Write-Host '   No.      RAM      CPU  Program' -ForegroundColor DarkGray } else { Write-Skip 'nothing' }
    for ($i = 0; $i -lt $free.Count; $i++) {
        $f = $free[$i]
        Write-Host ('  {0,3}   {1}  {2}  [{3}]' -f ($i + 1), (Format-CsUse $f.Use), $f.Text, $label[$f.Type]) -ForegroundColor White
    }
    Write-Step 'Starts with Windows, and stays'
    foreach ($k in $items | Where-Object { $_.Keep }) { Write-Skip "$(Format-CsUse $k.Use)  $($k.Text) ($($k.Keep))" }

    Write-Step 'Largest programs running now (close what you do not need before you play)'
    $kinds = $processes | Group-Object { Get-CsProcessKind $_.Name $_.Path } -AsHashTable -AsString
    if (-not $kinds) { $kinds = @{} }
    $largest = { param($List, [int]$Top) @($List | Where-Object { $_ } | Group-Object Name | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Use = Measure-CsUse $_.Group } } | Sort-Object { $_.Use.MB } -Descending | Select-Object -First $Top) }
    foreach ($g in & $largest $kinds['Other'] 12) { Write-Host "        $(Format-CsUse $g.Use)  $($g.Name -replace '\.exe$', '')$(if ($g.Use.Count -gt 1) { " x$($g.Use.Count)" })" }

    Write-Step 'Windows itself (for comparison: nothing here is offered)'
    foreach ($g in & $largest (@($kinds['Windows']) + @($kinds['Svchost'])) 6) { Write-Host "        $(Format-CsUse $g.Use)  $($g.Name -replace '\.exe$', '')$(if ($g.Use.Count -gt 1) { " x$($g.Use.Count)" })" }
    $os = Get-CimInstance Win32_OperatingSystem
    $gb = { param($KB) [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:N1}', $KB / 1MB) }
    Write-Host "`n  $($processes.Count) processes, $(& $gb ($os.TotalVisibleMemorySize - $os.FreePhysicalMemory)) of $(& $gb $os.TotalVisibleMemorySize) GB memory in use." -ForegroundColor White
    Write-Host '  CPU: average share of one core since the program started. Free memory alone does not raise FPS; a program that keeps the processor busy can cost some.' -ForegroundColor DarkGray
    $free | ForEach-Object { "$($_.Type):$($_.Name)" }
}

# Off: names of services or startup entries, or the keys Show-CsBackground returns.
function Step-Background($P, $O) {
    Write-Step 'Background programs you chose'
    $wanted = @(if (Test-CsOption $O 'Off') { $O['Off'] })
    if (-not $wanted.Count) { Write-Skip 'nothing chosen'; return }
    $items = @(Get-CsBackground $P @())
    $find = { param([string]$Text) $items | Where-Object { [string]::Equals($_.Name, $Text, 'OrdinalIgnoreCase') -or [string]::Equals("$($_.Type):$($_.Name)", $Text, 'OrdinalIgnoreCase') } }
    $names = foreach ($w in $wanted) {
        # powershell.exe -File hands "a,b" over as one text.
        if (@(& $find $w).Count) { $w } else { $w -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ } }
    }
    $done = @{}
    foreach ($n in $names) {
        $hits = @(& $find $n)
        if (-not $hits.Count) { Write-Bad "not found among the programs that start with Windows: $n"; continue }
        foreach ($h in $hits) {
            $key = "$($h.Type):$($h.Name):$($h.Path)"
            if ($done.ContainsKey($key)) { continue }
            $done[$key] = $true
            if ($h.Keep) { Write-Bad "stays on ($($h.Keep)): $($h.Text)"; continue }
            switch ($h.Type) {
                'Service' { New-CsChange 'OtherServices' ([pscustomobject]@{ Name = $h.Name; Start = 2 }) "service off: $($h.Text)" $null }
                'Startup' { New-CsRegChange $h.Path $h.Name 'Binary' ([byte[]](3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)) "startup off: $($h.Text)" }
                'Store'   { New-CsRegChange $h.Path 'State' 'DWord' 1 "startup off (Store app): $($h.Text)" }
            }
        }
    }
}

# Restore: a backup entry may only switch a service of other software back to automatic, never touch one of Windows or a protected one.
function Test-CsOtherServiceEntry($Entry, $P) {
    $name = "$($Entry.Name)"
    if (-not $name -or $name -match '[\\/]' -or "$($Entry.Start)" -ne '2') { return $false }
    if ($P.Protected -contains $name) { return $false }
    $path = "$(Get-CsRegValue "HKLM:\SYSTEM\CurrentControlSet\Services\$name" 'ImagePath')"
    if (-not $path) { return $true }   # uninstalled since: Restore reports it as gone
    $exe = Get-CsCommandExe $path
    $exe -like '*\*' -and (Get-CsProcessKind 'x.exe' $exe) -eq 'Other'
}
