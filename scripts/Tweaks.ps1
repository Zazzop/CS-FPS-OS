#requires -Version 5.1
<# Registry tweaks: telemetry, suggestions, Search box, Recall, Game Bar recording, Game Mode, mouse acceleration, Sticky Keys prompt, active hours, looks.
   -Extended adds svchost grouping, crash reports off, background Store apps off, OneDrive sync off, no phone linking or Resume, and SystemResponsiveness.
   -Max also switches the Search window off: typing in Start and Win+S do nothing. And the UAC prompt: programs get administrator rights without asking. #>
[CmdletBinding()]
param([switch]$Extended, [switch]$Max, [switch]$KeepOneDrive, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
$r = Invoke-CsRun -Steps Tweaks -Options $PSBoundParameters -Preview:$Preview
if ($r.Failed -or $r.FailedSteps.Count) { exit 1 }
