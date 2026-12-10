#requires -Version 5.1
<#
.SYNOPSIS
    CS-FPS-OS: strips Windows 11 down to what CS2 + Steam + FACEIT AC need.
.EXAMPLE
    .\CS-FPS-OS.ps1                 # menu
    .\CS-FPS-OS.ps1 -Mode Audit     # read-only: process count, RAM, FACEIT readiness
    .\CS-FPS-OS.ps1 -Mode Apply -Yes
    .\CS-FPS-OS.ps1 -Mode Restore
#>
[CmdletBinding()]
param(
    [ValidateSet('Menu', 'Audit', 'Apply', 'Restore')] [string]$Mode = 'Menu',
    [switch]$Yes,
    [switch]$KeepPrinter,
    [switch]$KeepBluetooth,
    [switch]$KeepWifi,
    [switch]$KeepOneDrive,
    [switch]$SkipAppx,
    [string]$BackupFile
)

$ErrorActionPreference = 'Continue'
if ($PSVersionTable.PSEdition -eq 'Core') {
    # AppX cmdlets are unreliable in PowerShell 7; rerun in Windows PowerShell.
    & "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @PSBoundParameters
    exit $LASTEXITCODE
}
Import-Module (Join-Path $PSScriptRoot 'src\CSFPSOS.psm1') -Force -DisableNameChecking

if (-not (Test-CsAdmin)) { Write-Host 'Run as administrator (use Run.bat).' -ForegroundColor Red; exit 1 }

function Show-Banner {
    Write-Host ''
    Write-Host '   ____ ____        _____ ____  ____         ___  ____  ' -ForegroundColor DarkYellow
    Write-Host '  / ___/ ___|      |  ___|  _ \/ ___|       / _ \/ ___| ' -ForegroundColor DarkYellow
    Write-Host ' | |   \___ \ _____| |_  | |_) \___ \ _____| | | \___ \ ' -ForegroundColor Yellow
    Write-Host ' | |___ ___) |_____|  _| |  __/ ___) |_____| |_| |___) |' -ForegroundColor Yellow
    Write-Host '  \____|____/      |_|   |_|   |____/       \___/|____/ ' -ForegroundColor White
    Write-Host '        CS2 + FACEIT only Windows. Nothing else runs.' -ForegroundColor DarkGray
    Write-Host ''
}

function Confirm-Apply {
    if ($Yes) { return $true }
    Write-Host ''
    Write-Host 'This disables ~130 services, removes ~50 built-in apps, uninstalls OneDrive and turns off' -ForegroundColor Yellow
    Write-Host 'telemetry, Search indexing, Widgets, Copilot, Xbox, Game Bar, remote access and startup apps.' -ForegroundColor Yellow
    Write-Host 'Everything except app removal is undone by Restore. Kept: FACEIT, Steam, VBS/HVCI, TPM,' -ForegroundColor Yellow
    Write-Host 'Secure Boot, Windows Update, Defender, audio, network, Discord/TeamSpeak capture.' -ForegroundColor Yellow
    (Read-Host "`nType YES to continue") -ceq 'YES'
}

$opts = @{ KeepPrinter = $KeepPrinter; KeepBluetooth = $KeepBluetooth; KeepWifi = $KeepWifi; KeepOneDrive = $KeepOneDrive; SkipAppx = $SkipAppx }
$restoreArgs = @{}; if ($BackupFile) { $restoreArgs.BackupFile = $BackupFile }

switch ($Mode) {
    'Audit'   { Get-CsAudit }
    'Apply'   { if (Confirm-Apply) { Invoke-CsApply @opts } }
    'Restore' { Invoke-CsRestore @restoreArgs }
    'Menu' {
        Show-Banner
        Write-Host '  [1] Audit    - process count, RAM, FACEIT readiness (changes nothing)'
        Write-Host '  [2] Apply    - strip Windows for CS2 + FACEIT'
        Write-Host '  [3] Restore  - undo the last Apply'
        Write-Host '  [Q] Quit'
        switch ((Read-Host "`n  Choice").Trim().ToUpper()) {
            '1' { Get-CsAudit }
            '2' { if (Confirm-Apply) { Invoke-CsApply @opts } }
            '3' { Invoke-CsRestore @restoreArgs }
        }
    }
}
