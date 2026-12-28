# CS-FPS-OS performance checks: things that really cost FPS or cause stutter and that no tweak can repair.
# Memory without XMP/EXPO, one memory module, a processor limit from msconfig, hard disks, old graphics drivers, devices
# without a driver. Read-only: every check only says what is wrong and where to change it.

# The speed on the label. With XMP off many BIOSes report the slow standard speed as the rated one, so the part number of the
# common gaming brands is read too: F4-3600C16 (G.Skill), CMK32GX4M2E3200C16 (Corsair), KF436C18 (Kingston), BL16G36C16 (Crucial).
function Get-CsRatedMemorySpeed([string]$PartNumber, [int]$Reported) {
    $rated = 0
    foreach ($p in 'F[45]-(\d{4})[CJ]\d', '^CM\w+?M\d\w(\d{4})[CZ]\d', '^KF[3-5](\d{2})[CS]\d', '^BL\d*\w*?G(\d{2})C\d') {
        $m = [regex]::Match($PartNumber.Trim(), $p, [Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant')
        if ($m.Success) { $rated = [int]$m.Groups[1].Value; if ($rated -lt 100) { $rated *= 100 }; break }
    }
    [math]::Max($rated, $Reported)
}

# $Modules: Win32_PhysicalMemory. Laptops have no XMP to switch on, and often run memory below its label by design.
function Get-CsMemoryChecks($Modules, [bool]$Laptop) {
    $all = @($Modules | Where-Object { $_ -and [double]$_.Capacity -gt 0 })
    if (-not $all.Count) { return New-CsCheck 'Memory speed' 'skip' 'not reported by the BIOS' }
    # The slowest module sets the speed of all.
    $now = [int](@($all | ForEach-Object { [int]$_.ConfiguredClockSpeed }) | Measure-Object -Minimum).Minimum
    $rated = [int](@($all | ForEach-Object { Get-CsRatedMemorySpeed "$($_.PartNumber)" ([int]$_.Speed) }) | Measure-Object -Minimum).Minimum
    $type = switch ([int]$all[0].SMBIOSMemoryType) { 26 { 'DDR4 ' } 34 { 'DDR5 ' } default { '' } }
    $base = switch ($type) { 'DDR4 ' { 2666 } 'DDR5 ' { 4800 } default { 0 } }
    if (-not $now) { New-CsCheck 'Memory speed' 'skip' 'not reported by the BIOS' }
    elseif ($Laptop) { New-CsCheck 'Memory speed' 'ok' "$type$now MT/s (fixed on most laptops)" }
    elseif ($now -lt $rated * 0.95) { New-CsCheck 'Memory speed' 'warn' "$type$now MT/s, the modules can do ${rated}: turn on XMP / EXPO / DOCP in the BIOS. CS2 depends on memory speed" }
    elseif ($now -le $base) { New-CsCheck 'Memory speed' 'skip' "$type$now MT/s is a standard speed. If the label of the modules shows more, turn on XMP / EXPO / DOCP in the BIOS" }
    else { New-CsCheck 'Memory speed' 'ok' "$type$now MT/s" }

    if ($all.Count -gt 1) { New-CsCheck 'Memory modules' 'ok' "$($all.Count) modules" }
    elseif ($Laptop) { New-CsCheck 'Memory modules' 'skip' 'one module reported. If the laptop has a free slot, a second module doubles the memory bandwidth' }
    else { New-CsCheck 'Memory modules' 'warn' 'only one: the processor gets half the memory bandwidth. A second equal module helps in CS2' }
}

# msconfig > Boot > Advanced options. People set these because of tweak guides; they can only take something away.
function Get-CsBootLimitChecks([string]$BcdText) {
    $found = @(
        foreach ($x in @(@('numproc', 'Number of processors'), @('truncatememory', 'Maximum memory'), @('removememory', 'Maximum memory'))) {
            $m = [regex]::Match($BcdText, "(?im)^$($x[0])\s+(\S+)")
            if ($m.Success) { New-CsCheck 'Processor and memory limit' 'warn' "Windows is limited ($($x[0]) $($m.Groups[1].Value)): msconfig > Boot > Advanced options, clear '$($x[1])', then restart" }
        }
    )
    if ($found.Count) { $found } else { New-CsCheck 'Processor and memory limit' 'ok' 'none' }
}

function Get-CsDriveCheck([string]$What, [string]$Media, [double]$FreeGB, [double]$TotalGB) {
    $free = "$([math]::Round($FreeGB)) GB free"
    if ($Media -eq 'HDD') { New-CsCheck $What 'warn' "on a hard disk ($free): slow loading and stutter. Move it to an SSD" }
    # SSDs slow down when nearly full, and Windows Update (which FACEIT needs) wants about 20 GB.
    elseif ($FreeGB -lt 20 -or ($TotalGB -gt 0 -and $FreeGB / $TotalGB -lt 0.05)) { New-CsCheck $What 'warn' "only $free. Windows Update, which FACEIT needs, wants about 20 GB: Settings > System > Storage" }
    else { New-CsCheck $What 'ok' "$(if ($Media) { "$Media, " })$free" }
}

function Get-CsDriveChecks {
    $letters = [ordered]@{ 'Windows drive' = $env:SystemDrive }
    $exe = try { Get-CsCs2Exe } catch { $null }
    if ($exe -and $exe -match '^[A-Za-z]:' -and $exe.Substring(0, 2) -ne $env:SystemDrive) { $letters['CS2 drive'] = $exe.Substring(0, 2) }
    foreach ($what in $letters.Keys) {
        try {
            $d = New-Object IO.DriveInfo $letters[$what]
            # Unknown for RAID and Storage Spaces: then only the free space counts.
            $media = try { "$((Get-Partition -DriveLetter $letters[$what][0] -ErrorAction Stop | Get-Disk -ErrorAction Stop | Get-PhysicalDisk -ErrorAction Stop | Select-Object -First 1).MediaType)" } catch { '' }
            Get-CsDriveCheck $what $(if ($media -in 'HDD', 'SSD') { $media } else { '' }) ($d.AvailableFreeSpace / 1GB) ($d.TotalSize / 1GB)
        } catch { New-CsCheck $what 'skip' 'not readable' }
    }
}

# A year, not a few months: CS2 rarely needs the newest driver, and old cards get few.
function Get-CsGpuDriverChecks($Gpus, [datetime]$Today = (Get-Date)) {
    $real = @($Gpus | Where-Object { $_ -and $_.DriverDate })
    $cards = @($real | Where-Object { Test-CsGpuDiscrete $_.Vendor $_.Name })
    if ($cards.Count) { $real = $cards }   # the integrated one does not draw the game
    foreach ($g in $real) {
        $date = [datetime]::MinValue
        if (-not [datetime]::TryParseExact("$($g.DriverDate)", 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$date)) { continue }
        # Windows' own fallback driver carries a date of 2006.
        if ($date.Year -le 2006) { New-CsCheck 'Graphics driver' 'warn' "$($g.Name): Windows' basic driver. Install the driver of the manufacturer" }
        elseif (($Today - $date).TotalDays -gt 365) { New-CsCheck 'Graphics driver' 'warn' "$($g.Name): from $($g.DriverDate), more than a year old. Look for a newer one at the manufacturer" }
        else { New-CsCheck 'Graphics driver' 'ok' "$($g.Name): from $($g.DriverDate)" }
    }
}

# 22 = switched off by the user, 24 and 45 = not connected: no fault. Names can identify a person (phones, headsets),
# so the report only holds the number.
function Get-CsFaultyDevices { @(Get-CsDevices | Where-Object { [int](Get-CsProp $_ 'ConfigManagerErrorCode') -notin 0, 22, 24, 45 }) }

function Get-CsPerformanceChecks($Gpus, [bool]$Admin) {
    $laptop = [bool](Test-CsHardware 'Laptop')
    try { Get-CsMemoryChecks @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop) $laptop } catch { New-CsCheck 'Memory speed' 'skip' 'not readable' }
    if ($Admin) {
        $bcd = (Invoke-CsNative 'bcdedit' @('/enum', '{current}')) -join "`n"
        if ($bcd) { Get-CsBootLimitChecks $bcd } else { New-CsCheck 'Processor and memory limit' 'skip' 'bcdedit returned nothing' }
    } else { New-CsCheck 'Processor and memory limit' 'skip' 'needs administrator rights' }
    Get-CsDriveChecks
    Get-CsGpuDriverChecks $Gpus
    try {
        $n = @(Get-CsFaultyDevices).Count
        if ($n) { New-CsCheck 'Device drivers' 'warn' "$n device(s) with a missing or faulty driver: see Device Manager" } else { New-CsCheck 'Device drivers' 'ok' 'no device reports a fault' }
    } catch { New-CsCheck 'Device drivers' 'skip' 'not readable' }
}
