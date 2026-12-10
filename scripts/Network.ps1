#requires -Version 5.1
#requires -RunAsAdministrator
<# Network adapters: energy saving off, interrupt moderation / flow control / LSO off, RSS on, discovery bindings and NetBIOS off, DSCP 46 for cs2.exe. #>
param()
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Network
