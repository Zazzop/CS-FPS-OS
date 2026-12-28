#requires -Version 5.1
<# Deletes temp files older than a day and empties the DNS cache. Not undoable, but nothing in there holds settings or saved games.
   -Shaders also empties the shader caches (NVIDIA, AMD, Intel, Windows, CS2). Only after a new graphics driver or with constant stutter:
   the game stutters more until the shaders are compiled again. -Preview only counts. #>
[CmdletBinding()]
param([switch]$Shaders, [switch]$Preview)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsClean -Shaders:$Shaders -Preview:$Preview
