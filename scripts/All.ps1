#requires -Version 5.1
<# Runs every step: Services, Tweaks, Tasks, Network, CS2, Gpu (report only unless -Hags), then Apps. -Preview shows the whole plan without changing anything.
   -Max also switches off printing (even with a printer, unless -KeepPrinter) and the services of virtual machines, WSL, Docker, AutoPlay and the data usage page,
   and the Search window: typing in Start and Win+S do nothing. And the UAC prompt: programs get administrator rights without asking.
   -Extended adds the unproven or feature-costing changes (see docs\DETAILS.md). -KeepStartup 'Spotify,Notion' keeps those startup apps.
   Exit code 1 means that a change failed. #>
[CmdletBinding()]
param([switch]$Extended, [switch]$Max, [switch]$KeepPrinter, [switch]$KeepBluetooth, [switch]$KeepWifi, [switch]$KeepOneDrive, [string[]]$KeepStartup, [switch]$DefenderExclusion, [switch]$Hags, [switch]$SkipApps, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
$steps = @('Services', 'Tweaks', 'Tasks', 'Network', 'CS2', 'Gpu')
if (-not $SkipApps) { $steps += 'Apps' }
$r = Invoke-CsRun -Steps $steps -Options $PSBoundParameters -Preview:$Preview
if ($r.Failed -or $r.FailedSteps.Count) { exit 1 }
