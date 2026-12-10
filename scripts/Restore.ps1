#requires -Version 5.1
#requires -RunAsAdministrator
<# Undoes every CS-FPS-OS run (newest first). Removed apps are not reinstalled. #>
param([string]$BackupFile)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
if ($BackupFile) { Invoke-CsRestore -BackupFile $BackupFile } else { Invoke-CsRestore }
