#requires -Version 5.1
<# Runs every step: Services, Tweaks, Tasks, Network, CS2, then Apps. -Preview shows the whole plan without changing anything. #>
[CmdletBinding()]
param([switch]$KeepPrinter, [switch]$KeepBluetooth, [switch]$KeepWifi, [switch]$KeepOneDrive, [switch]$DefenderExclusion, [switch]$SkipApps, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
$steps = @('Services', 'Tweaks', 'Tasks', 'Network', 'CS2')
if (-not $SkipApps) { $steps += 'Apps' }
Invoke-CsRun -Steps $steps -Options $PSBoundParameters -Preview:$Preview
