#requires -Version 5.1
<#
.SYNOPSIS
    CS-FPS-OS menu. Each choice runs one script from .\scripts.
.DESCRIPTION
    Right-click > Run with PowerShell, or:
        powershell -ExecutionPolicy Bypass -File .\CS-FPS-OS.ps1
    The menu asks for administrator rights once, then stays open until you quit.
    Every script in .\scripts can also be run on its own (see README).
#>

$ErrorActionPreference = 'Continue'
$scripts = Join-Path $PSScriptRoot 'scripts'

# Downloaded ZIPs carry the "from the internet" mark; unblock so child scripts load.
Get-ChildItem $PSScriptRoot -Recurse -Include *.ps1, *.psm1, *.psd1 -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
# Windows PowerShell 5.1 is required: AppX cmdlets are unreliable in PowerShell 7.
if (-not $isAdmin -or $PSVersionTable.PSEdition -eq 'Core') {
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $arg = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    if ($isAdmin) { & $ps -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath }
    else {
        try { Start-Process $ps -ArgumentList $arg -Verb RunAs -ErrorAction Stop }
        catch { Write-Host 'Administrator rights are required. Accept the UAC prompt to continue.' -ForegroundColor Red; Start-Sleep 3 }
    }
    exit
}
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force

$menu = @(
    @{ Key = '1'; Script = 'Audit';    Text = 'Audit         process count, RAM, hardware, network, FACEIT readiness (read-only)' }
    @{ Key = 'H'; Script = 'Audit';    Text = 'Audit report  same, and saves it to the Desktop as HTML + JSON'; Args = @{ Html = $true; Json = $true } }
    @{ Key = 'P'; Script = 'All';      Text = 'Preview ALL   show every change Apply ALL would make (changes nothing)'; Args = @{ Preview = $true } }
    @{ Key = '2'; Script = 'All';      Text = 'Apply ALL     every step below (3-8)'; Confirm = $true }
    @{ Key = '3'; Script = 'Services'; Text = 'Services      disable ~100 unneeded services (hardware-aware)'; Confirm = $true }
    @{ Key = '4'; Script = 'Tweaks';   Text = 'Tweaks        telemetry, svchost grouping, Widgets, Copilot, Game Bar, mouse, visuals'; Confirm = $true }
    @{ Key = '5'; Script = 'Tasks';    Text = 'Tasks         scheduled tasks + startup apps' ; Confirm = $true }
    @{ Key = '6'; Script = 'Network';  Text = 'Network       adapter latency tuning, NetBIOS/discovery off, DSCP for CS2'; Confirm = $true }
    @{ Key = '7'; Script = 'CS2';      Text = 'CS2           fullscreen optimizations off, high-performance GPU'; Confirm = $true }
    @{ Key = '8'; Script = 'Apps';     Text = 'Apps          remove OneDrive + ~50 built-in apps (NOT undoable)'; Confirm = $true; Hard = $true }
    @{ Key = 'G'; Script = 'GPU';      Text = 'GPU           turn on hardware-accelerated GPU scheduling if supported (optional, reboot)'; Confirm = $true; Args = @{ Hags = $true } }
    @{ Key = '9'; Script = 'Restore';  Text = 'Restore       undo everything CS-FPS-OS changed (except removed apps)'; Confirm = $true }
)

function Show-Menu {
    Clear-Host
    Write-Host ''
    Write-Host '   ____ ____        _____ ____  ____         ___  ____  ' -ForegroundColor DarkYellow
    Write-Host '  / ___/ ___|      |  ___|  _ \/ ___|       / _ \/ ___| ' -ForegroundColor DarkYellow
    Write-Host ' | |   \___ \ _____| |_  | |_) \___ \ _____| | | \___ \ ' -ForegroundColor Yellow
    Write-Host ' | |___ ___) |_____|  _| |  __/ ___) |_____| |_| |___) |' -ForegroundColor Yellow
    Write-Host '  \____|____/      |_|   |_|   |____/       \___/|____/ ' -ForegroundColor White
    Write-Host '        CS2 + FACEIT only Windows. Nothing else runs.' -ForegroundColor DarkGray
    Write-Host ''
    foreach ($m in $menu) {
        $color = if ($m.Script -eq 'Restore') { 'Cyan' } elseif ($m.ContainsKey('Hard')) { 'Yellow' } else { 'Gray' }
        Write-Host "  [$($m.Key)] $($m.Text)" -ForegroundColor $color
    }
    Write-Host '  [Q] Quit'
    Write-Host ''
    Write-Host '  Never touched: TPM, Secure Boot, VBS/HVCI, bcdedit, Windows Update, Defender, power plan.'
    if ($script:otherUser) { Write-Host "`n  [!] Signed in as $script:otherUser but running as $env:USERNAME: per-user settings will go to this admin account." -ForegroundColor Yellow }
}

# Warn once if a different (admin) account was used to elevate: HKCU settings would miss the gamer.
$script:otherUser = $null
try {
    $shell = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | Select-Object -First 1
    if ($shell -and (Invoke-CimMethod -InputObject $shell -MethodName GetOwnerSid).Sid -ne [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) {
        $o = Invoke-CimMethod -InputObject $shell -MethodName GetOwner; $script:otherUser = "$($o.Domain)\$($o.User)"
    }
} catch { Write-Verbose $_.Exception.Message }

while ($true) {
    Show-Menu
    $choice = (Read-Host "`n  Choice").Trim().ToUpperInvariant()
    if ($choice -eq 'Q') { break }
    $item = $menu | Where-Object { $_.Key -eq $choice }
    if (-not $item) { continue }

    if ($item.ContainsKey('Confirm')) {
        $word = if ($item.ContainsKey('Hard') -or $item.Script -eq 'All') { 'YES' } else { 'Y' }
        if ($item.Script -eq 'All') {
            Write-Host "`n  Disables ~100 services, removes ~50 apps and OneDrive, tunes network adapters." -ForegroundColor Yellow
            Write-Host '  Everything except app removal is undone by [9] Restore.' -ForegroundColor Yellow
        }
        if ((Read-Host "`n  Run '$($item.Script)'? Type $word to continue") -ne $word) { continue }
    }

    $runArgs = if ($item.ContainsKey('Args')) { $item.Args } else { @{} }
    & (Join-Path $scripts "$($item.Script).ps1") @runArgs
    Write-Host ''
    Read-Host '  Press Enter to return to the menu' | Out-Null
}
