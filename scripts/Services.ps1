#requires -Version 5.1
<# Disables ~100 unneeded services. Printer / Bluetooth / Wi-Fi / laptop / touch / Xbox pad / HDD / domain groups stay on when this PC needs them. -Preview shows the plan without changing anything. #>
[CmdletBinding()]
param([switch]$KeepPrinter, [switch]$KeepBluetooth, [switch]$KeepWifi, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Services -Options $PSBoundParameters -Preview:$Preview
