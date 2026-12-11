#requires -Version 5.1
<# cs2.exe: fullscreen optimizations off, high-performance GPU. -DefenderExclusion also excludes the CS2 folder from Defender (security trade-off, see README). #>
[CmdletBinding()]
param([switch]$DefenderExclusion, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps CS2 -Options $PSBoundParameters -Preview:$Preview
