#requires -Version 5.1
<#
.SYNOPSIS
    CS-FPS-OS menu: Apply or Revert. Each choice runs one script from .\scripts.
.DESCRIPTION
    Right-click > Run with PowerShell, or:
        powershell -ExecutionPolicy Bypass -File .\CS-FPS-OS.ps1
    The menu asks for administrator rights once, then stays open until you quit.
    Single steps, Audit, Clean and other options: run the scripts in .\scripts (see docs\DETAILS.md).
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
    @{ Key = '1'; Script = 'All';     Text = 'Apply    every setting, for the fewest Windows processes'; Confirm = 'YES'; Args = @{ Extended = $true; Max = $true } }
    @{ Key = '2'; Script = 'Restore'; Text = 'Revert   undo everything CS-FPS-OS changed (except removed apps)'; Confirm = 'Y' }
)

# What Apply does, and what it costs. Details: docs\DETAILS.md.
$applyCosts = @(
    'Services, scheduled tasks, startup apps (Store apps too) and vendor telemetry are switched off'
    'svchost grouping:         fewer processes, less isolation between Windows services'
    'SEARCH off:               typing in Start and Win+S do nothing. Open apps from the Start menu list'
    'Search indexing off:      searching in Explorer and Outlook gets slower or misses files'
    'Crash reports and diagnostics off: crashes are harder to explain, troubleshooters stop working'
    'No Night light, Phone Link, Win+V history, Remote Desktop, file sharing or mobile hotspot'
    'PRINTING off, even if you have a printer. Hyper-V, WSL, VMware, VirtualBox and Docker stop working'
    'Store apps may not run in the background: no notifications from them. No data usage page or data limits. No AutoPlay for USB drives'
    'UAC PROMPT OFF:           Windows no longer asks before a program gets administrator rights. Malware is not asked either'
    'Network power saving and interrupt moderation off, DSCP 46 and no fullscreen optimizations for cs2.exe'
)
$removedApps = @(
    'OneDrive (kept when your Desktop, Documents or Pictures are inside it)'
    'Outlook, Mail, Sticky Notes, OneNote, To Do, Camera, Sound Recorder, Clipchamp, Media Player, Phone Link'
    'Xbox app and Game Bar, Copilot, Widgets, Teams, Bing apps, Solitaire, Maps and more'
    'Netflix, Prime Video, Disney+, Amazon, TikTok, Instagram, Facebook, LinkedIn, Candy Crush, Whiteboard, Journal, PC Manager'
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
    Write-Host "  Processes running now: $(@(Get-Process).Count)`n" -ForegroundColor White
    foreach ($m in $menu) {
        Write-Host "  [$($m.Key)] $($m.Text)" -ForegroundColor $(if ($m.Script -eq 'Restore') { 'Cyan' } else { 'Yellow' })
    }
    Write-Host '  [Q] Quit'
    Write-Host ''
    Write-Host '  Never touched: TPM, Secure Boot, VBS/HVCI, bcdedit, Windows Update, Defender, power plan.' -ForegroundColor DarkGray
    if ($script:otherUser) { Write-Host "`n  [!] Signed in as $script:otherUser but running as ${env:USERNAME}: per-user settings will go to this admin account." -ForegroundColor Yellow }
}

# Warn once if a different (admin) account was used to elevate: HKCU settings would miss the gamer.
$script:otherUser = $null
try {
    $shell = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | Select-Object -First 1
    if ($shell -and (Invoke-CimMethod -InputObject $shell -MethodName GetOwnerSid).Sid -ne [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) {
        $o = Invoke-CimMethod -InputObject $shell -MethodName GetOwner; $script:otherUser = "$($o.Domain)\$($o.User)"
    }
} catch { Write-Verbose $_.Exception.Message }

function Show-ApplyInfo {
    Write-Host "`n  What Apply does:" -ForegroundColor Yellow
    foreach ($line in $applyCosts) { Write-Host "    - $line" }
    Write-Host "`n  Apps it REMOVES. Revert does not bring them back, and notes, mail accounts or recordings kept only in them can be lost:" -ForegroundColor Red
    foreach ($line in $removedApps) { Write-Host "    - $line" }
    Write-Host "`n  Everything else is undone by [2] Revert. No FPS gain has been measured." -ForegroundColor Yellow
}

while ($true) {
    Show-Menu
    $choice = (Read-Host "`n  Choice").Trim().ToUpperInvariant()
    if ($choice -eq 'Q') { break }
    $item = $menu | Where-Object { $_.Key -eq $choice }
    if (-not $item) { continue }

    $runArgs = @{}
    if ($item.ContainsKey('Args')) { foreach ($k in $item.Args.Keys) { $runArgs[$k] = $item.Args[$k] } }
    if ($item.Script -eq 'All') {
        Show-ApplyInfo
        if ($script:otherUser) { Write-Host "`n  [!] You are signed in as $script:otherUser. Per-user settings would go to $env:USERNAME instead." -ForegroundColor Yellow }
        $answer = (Read-Host "`n  Type $($item.Confirm) to apply, P to only list every change, or press Enter to go back").Trim()
        if ($answer -eq 'P') { $runArgs['Preview'] = $true }
        elseif ($answer -ne $item.Confirm) { continue }
    } elseif ((Read-Host "`n  Undo everything? Type $($item.Confirm) to continue").Trim() -ne $item.Confirm) { continue }

    try { & (Join-Path $scripts "$($item.Script).ps1") @runArgs }
    catch { Write-Host "  [!] $($_.Exception.Message)" -ForegroundColor Red }
    Write-Host ''
    Read-Host '  Press Enter to return to the menu' | Out-Null
}
