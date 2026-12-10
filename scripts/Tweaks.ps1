#requires -Version 5.1
#requires -RunAsAdministrator
<# Registry tweaks: telemetry, svchost grouping, Search box, Widgets, Copilot, Recall, Game Bar, Game Mode, mouse acceleration, visual effects. #>
param()
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Tweaks
