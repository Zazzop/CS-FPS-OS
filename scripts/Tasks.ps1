#requires -Version 5.1
<# Disables telemetry / updater scheduled tasks and startup apps (keeps game, voice, drivers, peripherals, security/VPN and OEM tools). #>
[CmdletBinding()]
param([switch]$KeepOneDrive, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Tasks -Options $PSBoundParameters -Preview:$Preview
