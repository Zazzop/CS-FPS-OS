#requires -Version 5.1
#requires -RunAsAdministrator
<# cs2.exe: fullscreen optimizations off, high-performance GPU, Defender exclusion for the CS2 folder. #>
param()
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps CS2
