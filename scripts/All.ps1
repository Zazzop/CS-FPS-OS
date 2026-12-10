#requires -Version 5.1
#requires -RunAsAdministrator
<# Runs every step: Services, Tweaks, Tasks, Network, CS2, then Apps. #>
param([switch]$KeepPrinter, [switch]$KeepBluetooth, [switch]$KeepWifi, [switch]$KeepOneDrive, [switch]$SkipApps)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
$steps = @('Services', 'Tweaks', 'Tasks', 'Network', 'CS2')
if (-not $SkipApps) { $steps += 'Apps' }
[void]$PSBoundParameters.Remove('SkipApps')
Invoke-CsRun -Steps $steps -Options $PSBoundParameters
