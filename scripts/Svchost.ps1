#requires -Version 5.1
<# svchost grouping only: Windows services share processes again, so Task Manager shows fewer svchost.exe. No FPS gain, less isolation between services.
   The same setting is part of -Extended; this script makes that one change and nothing else. Active after Restart (not after Shut down with Fast Startup). #>
[CmdletBinding()]
param([switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
$r = Invoke-CsRun -Steps Svchost -Options @{} -Preview:$Preview
if ($r.Failed -or $r.FailedSteps.Count) { exit 1 }
