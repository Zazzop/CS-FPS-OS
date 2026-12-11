#requires -Version 5.1
<# Network adapters: energy saving off, interrupt moderation / flow control / LSO off, RSS on, discovery bindings and NetBIOS off, DSCP 46 for cs2.exe. #>
[CmdletBinding()]
param([switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Network -Options $PSBoundParameters -Preview:$Preview
