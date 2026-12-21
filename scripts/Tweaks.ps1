#requires -Version 5.1
<# Registry tweaks: telemetry, svchost grouping, Search box, Widgets, Copilot, Recall, Game Bar, Game Mode, mouse acceleration, visual effects. #>
[CmdletBinding()]
param([switch]$KeepOneDrive, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Tweaks -Options $PSBoundParameters -Preview:$Preview
