#requires -Version 5.1
#requires -RunAsAdministrator
<# Uninstalls OneDrive and ~50 built-in apps for all users. NOT undone by Restore. #>
param([switch]$KeepOneDrive)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Apps -Options $PSBoundParameters
