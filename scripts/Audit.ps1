#requires -Version 5.1
<# Read-only report: process count, RAM, detected hardware, network adapters, FACEIT readiness. #>
[CmdletBinding()]
param()
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Get-CsAudit
