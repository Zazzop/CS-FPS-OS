#requires -Version 5.1
<# Uninstalls OneDrive and ~50 built-in apps for all users. NOT undone by Restore. #>
[CmdletBinding()]
param([switch]$KeepOneDrive, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Apps -Options $PSBoundParameters -Preview:$Preview
