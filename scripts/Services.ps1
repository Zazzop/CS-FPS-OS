#requires -Version 5.1
<# Disables services a CS2 PC does not need. Printer / Bluetooth / Wi-Fi / laptop / touch / domain groups stay on when this PC needs them.
   -Max also switches off printing (even with a printer, unless -KeepPrinter) and the services of virtual machines, WSL, Docker, AutoPlay and the data usage page.
   -Extended adds Search indexing, SysMain, crash reports, diagnostics, clipboard history, Night light / Phone Link and Intel, HP and Dell telemetry. -Preview shows the plan without changing anything. #>
[CmdletBinding()]
param([switch]$Extended, [switch]$Max, [switch]$KeepPrinter, [switch]$KeepBluetooth, [switch]$KeepWifi, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
$r = Invoke-CsRun -Steps Services -Options $PSBoundParameters -Preview:$Preview
if ($r.Failed -or $r.FailedSteps.Count) { exit 1 }
