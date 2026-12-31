#requires -Version 5.1
<# Background programs of other companies: shows what starts with Windows, with its memory and processor use, and switches off only what you pick.
   Without -Off it lists everything and asks for numbers. -Off 'Spotify,AnyDesk' does it without asking. -Preview changes nothing.
   Anti-cheat, drivers, antivirus, VPN and security updates stay. Active after a restart. Undo: scripts\Restore.ps1. #>
[CmdletBinding()]
param([string[]]$Off, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
if (-not $Off) {
    $keys = @(Show-CsBackground)
    if ($Preview -or -not $keys.Count) { return }
    if (-not (Test-CsAdmin)) { Write-Host "`n  To switch something off, run this as administrator." -ForegroundColor Yellow; return }
    while (-not $Off) {
        $answer = Read-Host "`n  Numbers to switch off, for example 1,3,5-7 (Enter = change nothing)"
        if (-not "$answer".Trim()) { return }
        try { $Off = @(Select-CsBackground $answer $keys) } catch { Write-Host "  $($_.Exception.Message)" -ForegroundColor Yellow }
    }
}
$r = Invoke-CsRun -Steps Background -Options @{ Off = $Off } -Preview:$Preview
if ($r.Failed -or $r.FailedSteps.Count) { exit 1 }
