# Audit: a read-only report. Loaded by CSFPSOS.psm1.

function Write-Good([string]$Text) { Write-Host "  [+] $Text" -ForegroundColor Green }

# What this Windows version means for security updates and FACEIT, as of December 2026.
#   https://learn.microsoft.com/windows/release-health/windows11-release-information
#   https://support.faceit.com/hc/en-us/articles/23117181142556
# Level: Good, Warn (works, but read it) or Bad.
function Get-CsWindowsVerdict([int]$Build, [string]$Edition) {
    if ($Build -lt 19045) { return @{ Level = 'Bad'; Text = 'too old: FACEIT needs Windows 10 22H2 with ESU, or a supported Windows 11' } }
    if ($Build -lt 22000) { return @{ Level = 'Warn'; Text = 'Windows 10 22H2: FACEIT accepts it only with Extended Security Updates (ESU) turned on, and requires Windows 11 from October 2027' } }
    if ($Build -lt 26100) { return @{ Level = 'Bad'; Text = 'this Windows 11 version no longer gets security updates. Install the current version: FACEIT refuses PCs without recent updates' } }
    # Home and Pro. Enterprise, Education and LTSC keep getting updates for 24H2.
    if ($Build -lt 26200 -and $Edition -match '^(Core|Professional)') { return @{ Level = 'Bad'; Text = 'Windows 11 24H2 Home/Pro no longer gets security updates since October 2026. Install 25H2 or 26H2: FACEIT refuses PCs without recent updates' } }
    @{ Level = 'Good'; Text = 'supported Windows 11' }
}

# True when a boot option is present in "bcdedit /enum" and its value is not a "no". The option names are never
# translated, the values are (No, Hayir, Nein, Nyet...).
function Test-CsBootFlag([string]$BcdText, [string]$Flag) {
    $m = [regex]::Match($BcdText, "(?im)^$Flag\s+(\S+)")
    # Latin N..., Hay(ir), Off, Ei, and "no" in Cyrillic, Greek, Japanese, Chinese, Korean and Arabic.
    $m.Success -and -not (Test-CsMatch $m.Groups[1].Value '^(N|Hay|Off|Ei|\u041D|\u038C|\u039F|\u3044|\u5426|\uC544|\u0644)')
}

# One row per active display: Name, Width, Height, Hz, MaxHz (highest rate at the same resolution).
function Get-CsDisplays {
    if (-not ('CsFpsOs.Display' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
namespace CsFpsOs {
    public static class Display {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DEVMODE {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
            public short SpecVersion, DriverVersion, Size, DriverExtra;
            public int Fields, PositionX, PositionY, Orientation, FixedOutput;
            public short Color, Duplex, YResolution, TTOption, Collate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string FormName;
            public short LogPixels;
            public int BitsPerPel, Width, Height, Flags, Frequency;
            public int ICMMethod, ICMIntent, MediaType, DitherType, Reserved1, Reserved2, PanningWidth, PanningHeight;
        }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DISPLAY_DEVICE {
            public int cb;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
            public int StateFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
        }
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string device, int mode, ref DEVMODE settings);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplayDevices(string device, int index, ref DISPLAY_DEVICE info, int flags);
        public static string[] List() {
            var rows = new List<string>();
            for (int i = 0; i < 32; i++) {
                var d = new DISPLAY_DEVICE(); d.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE));
                if (!EnumDisplayDevices(null, i, ref d, 0)) break;
                if ((d.StateFlags & 1) == 0) continue;
                var now = new DEVMODE(); now.Size = (short)Marshal.SizeOf(typeof(DEVMODE));
                if (!EnumDisplaySettings(d.DeviceName, -1, ref now)) continue;
                int max = now.Frequency;
                for (int m = 0; m < 5000; m++) {
                    var x = new DEVMODE(); x.Size = (short)Marshal.SizeOf(typeof(DEVMODE));
                    if (!EnumDisplaySettings(d.DeviceName, m, ref x)) break;
                    if (x.Width == now.Width && x.Height == now.Height && x.Frequency > max) max = x.Frequency;
                }
                rows.Add(d.DeviceName + "|" + now.Width + "|" + now.Height + "|" + now.Frequency + "|" + max);
            }
            return rows.ToArray();
        }
    }
}
'@
    }
    foreach ($row in [CsFpsOs.Display]::List()) {
        $f = $row -split '\|'
        [pscustomobject]@{ Name = $f[0] -replace '^\\\\\.\\', ''; Width = [int]$f[1]; Height = [int]$f[2]; Hz = [int]$f[3]; MaxHz = [int]$f[4] }
    }
}

# Startup tasks of Store apps. Only listed: Microsoft does not document this key, so CS-FPS-OS does not write to it.
# State 2 is "enabled" (StartupTaskState).
function Get-CsStoreStartup {
    $root = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'
    if (-not (Test-Path -LiteralPath $root)) { return }
    foreach ($app in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
        foreach ($task in @(Get-ChildItem -LiteralPath $app.PSPath -ErrorAction SilentlyContinue)) {
            if ($task.GetValue('State', $null) -is [int] -and $task.GetValue('State') -eq 2) { "$($app.PSChildName -replace '_[^_]+$', '') ($($task.PSChildName))" }
        }
    }
}

function Show-CsAuditGame {
    Write-Step 'Display, startup and CPU'
    try {
        foreach ($d in Get-CsDisplays) {
            $text = "$($d.Name): $($d.Width)x$($d.Height) at $($d.Hz) Hz"
            if ($d.MaxHz - $d.Hz -ge 3) { Write-Bad "$text, but it can do $($d.MaxHz) Hz: Settings > System > Display > Advanced display" } else { Write-Good $text }
        }
    } catch { Write-Skip "Display modes could not be read: $(Get-CsErrorText $_)" }

    try {
        $on = @(Get-CsStartupEntries | Where-Object { -not $_.Off } | ForEach-Object { $_.Name })
        Write-Host "  Starts at sign-in ($($on.Count)): $($on -join ', ')"
        $store = @(Get-CsStoreStartup)
        if ($store.Count) { Write-Host "  Store apps that start at sign-in ($($store.Count)): $($store -join ', ')"; Write-Host '    CS-FPS-OS only lists these. Switch them off in Settings > Apps > Startup.' -ForegroundColor DarkGray }
    } catch { Write-Skip "Startup apps could not be read: $(Get-CsErrorText $_)" }

    if (-not (Test-CsHardware 'DualCcdX3D')) { return }
    Write-Host "  $(Get-CsCpuName): only one of its two dies has V-Cache. Windows must run CS2 on that one, which needs all of this:"
    $gameBar = @(Get-AppxPackage -Name 'Microsoft.XboxGamingOverlay' -ErrorAction SilentlyContinue).Count
    if ($gameBar) { Write-Good 'Xbox Game Bar installed' } else { Write-Bad 'Xbox Game Bar is missing: install it from Microsoft Store (9NZKPSTSNW4P)' }
    if ((Get-CsRegValue 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled') -eq 0) { Write-Bad 'Game Mode is off: Settings > Gaming > Game Mode' } else { Write-Good 'Game Mode on' }
    if (@(Get-CsDevices | Where-Object { Test-CsMatch $_.FriendlyName '3D V-Cache' }).Count) { Write-Good 'AMD 3D V-Cache driver present' } else { Write-Bad 'AMD 3D V-Cache driver not found: install the AMD chipset driver' }
    $plan = Get-CsRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes' 'ActivePowerScheme'
    if ($plan -eq '381b4222-f694-41f0-9685-ff5bb260df2e') { Write-Good 'Balanced power plan' } else { Write-Bad 'The power plan is not Balanced. A High performance plan can keep Windows from parking the other die.' }
}

function Show-CsAuditDefender {
    try {
        $mp = Get-MpPreference -ErrorAction Stop
        if ($mp.ScanOnlyIfIdleEnabled) { Write-Good 'Defender scheduled scans wait until the PC is idle' }
        else { Write-Bad 'Defender scheduled scans may start while you play. Default is only when idle: Set-MpPreference -ScanOnlyIfIdleEnabled $true' }
        $ex = @($mp.ExclusionPath | Where-Object { $_ })
        if ($ex.Count -and (Test-CsAdmin)) { Write-Host "  Defender skips $($ex.Count) folder(s): $($ex -join ', ')" }
    } catch { Write-Skip "Defender settings not readable (another antivirus?): $(Get-CsErrorText $_)" }
}

function Show-CsAuditBoot {
    $ok = $true
    try { if (Confirm-SecureBootUEFI -ErrorAction Stop) { Write-Good 'Secure Boot on' } else { Write-Bad 'Secure Boot off'; $ok = $false } }
    catch { Write-Bad 'Secure Boot unsupported (Legacy/CSM boot?)'; $ok = $false }
    # https://support.microsoft.com/help/5068202. Report only: Windows Update does this by itself.
    $cert = Get-CsRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing' 'UEFICA2023Status'
    $certError = Get-CsRegValue 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing' 'UEFICA2023Error'
    if ($cert -eq 'Updated') { Write-Good 'Secure Boot certificates: 2023 version installed' }
    elseif ($cert) { Write-Host "  [-] Secure Boot certificates (2023 version): $cert$(if ($certError) { ", error $certError" }). Windows Update installs them; FACEIT has not said that it checks this." -ForegroundColor DarkGray }
    try {
        $tpm = Get-Tpm -ErrorAction Stop
        if ($tpm.TpmPresent -and $tpm.TpmReady) { Write-Good 'TPM ready' } else { Write-Bad 'TPM not ready'; $ok = $false }
    } catch { Write-Bad 'TPM state unknown' }

    $bcd = (Invoke-CsNative 'bcdedit' @('/enum', '{current}')) -join "`n"
    foreach ($flag in 'testsigning', 'nointegritychecks', 'debug') {
        if (Test-CsBootFlag $bcd $flag) { Write-Bad "bcdedit $flag is on: FACEIT will refuse to start"; $ok = $false }
    }
    if ($bcd -match '(?im)^nx\s+AlwaysOff') { Write-Bad 'DEP (nx) AlwaysOff: FACEIT will refuse'; $ok = $false }
    if ($bcd -match '(?im)^hypervisorlaunchtype\s+Off') { Write-Bad 'hypervisorlaunchtype Off: VBS cannot run'; $ok = $false }
    # Only there when a guide or a board tool set them. Not a FACEIT blocker, but slow.
    foreach ($flag in 'useplatformclock', 'useplatformtick', 'disabledynamictick') {
        if (Test-CsBootFlag $bcd $flag) { Write-Bad "bcdedit $flag is on (left by a tweak guide or a board tool). It can cost performance; FACEIT explains it: https://support.faceit.com/hc/en-us/articles/14605964372124" }
    }
    $ok
}

function Get-CsAudit {
    [CmdletBinding()] param()
    $script:HwCache = @{}
    $p = Get-CsProfile
    $os = Get-CimInstance Win32_OperatingSystem
    $procs = @(Get-Process)
    $usedGB = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 2)
    $totalGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)

    Write-Step 'System'
    Write-Host ("  Processes: {0}   svchost: {1}   running services: {2}" -f $procs.Count,
        @($procs | Where-Object { $_.Name -eq 'svchost' }).Count, @(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Running' }).Count)
    Write-Host "  RAM in use: $usedGB GB of $totalGB GB"
    Write-Host '  Largest processes:'
    $procs | Sort-Object WorkingSet64 -Descending | Select-Object -First 12 | ForEach-Object {
        Write-Host ("    {0,-32} {1,7:N0} MB" -f $_.Name, ($_.WorkingSet64 / 1MB))
    }
    $other = Get-CsUserMismatch
    if ($other) { Write-Bad "Signed-in user is $other; this window runs as another account (per-user settings would go there)." }
    Show-CsAuditDefender

    Write-Step 'Hardware detected (decides which service groups stay on)'
    foreach ($k in 'Printer', 'Bluetooth', 'Wifi', 'Laptop', 'Touch', 'XboxPad', 'Hdd', 'SmartCard', 'DualCcdX3D', 'Domain') {
        Write-Host ("  {0,-10} {1}" -f $k, $(if (Test-CsHardware $k) { 'yes' } else { 'no' }))
    }

    Show-CsAuditGame

    Write-Step 'Network adapters'
    $keys = @($p.NicProperties.Keys) + @($p.Extended.NicProperties.Keys)
    foreach ($a in Get-CsPhysicalAdapters) {
        Write-Host ("  {0} - {1} [{2}, {3}]" -f $a.Name, $a.InterfaceDescription, $a.Status, $a.LinkSpeed)
        foreach ($pr in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue | Where-Object { $keys -contains $_.RegistryKeyword })) {
            Write-Host ("    {0,-38} {1}" -f $pr.DisplayName, $pr.DisplayValue) -ForegroundColor DarkGray
        }
    }

    Write-Step 'FACEIT readiness'
    $ok = $true
    $cv = Get-Item 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$cv.GetValue('CurrentBuildNumber')
    $verdict = Get-CsWindowsVerdict $build "$($cv.GetValue('EditionID'))"
    $text = "Windows build $build.$($cv.GetValue('UBR')) ($($cv.GetValue('DisplayVersion')), $($cv.GetValue('EditionID'))): $($verdict.Text)"
    if ($verdict.Level -eq 'Good') { Write-Good $text } else { Write-Bad $text }
    if ($verdict.Level -eq 'Bad') { $ok = $false }
    $branch = Get-CsRegValue 'HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\UI\Selection' 'UIBranch'
    if ($branch) { Write-Bad "Enrolled in Windows Insider '$branch': FACEIT does not support Insider builds"; $ok = $false }
    if (-not (Test-CsAdmin)) { Write-Skip 'Not elevated: Secure Boot, TPM and bcdedit checks need administrator rights' }
    elseif (-not (Show-CsAuditBoot)) { $ok = $false }

    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
    if ($dg) {
        if ($dg.VirtualizationBasedSecurityStatus -eq 2) { Write-Good 'VBS running' } else { Write-Bad 'VBS not running: FACEIT requires VBS and IOMMU for more and more players, starting at high Elo' }
        if (@($dg.SecurityServicesRunning) -contains 2) { Write-Good 'Memory Integrity (HVCI) on' } else { Write-Bad 'Memory Integrity off: turn it on for security. FACEIT may ask for it' }
    }
    foreach ($svc in 'FACEIT', 'wuauserv', 'CryptSvc', 'W32Time', 'Winmgmt', 'BFE') {
        $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
        if (-not $s) { if ($svc -eq 'FACEIT') { Write-Skip 'FACEIT AC not installed' }; continue }
        if ($s.StartType -eq 'Disabled') { Write-Bad "$svc is Disabled: set it back to Manual"; $ok = $false } else { Write-Good "$svc $($s.StartType)" }
    }
    Show-CsRetiredHint $p
    if ($ok) { Write-Host "`n  FACEIT checks passed." -ForegroundColor Green } else { Write-Host "`n  Fix the items marked [!] before queueing on FACEIT." -ForegroundColor Yellow }
}
