#requires -Version 5.1
#requires -RunAsAdministrator
<# Undoes every CS-FPS-OS run (newest first). Backups are checked before use. Removed apps are not reinstalled. #>
[CmdletBinding()]
param([string]$BackupFile)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
if ($BackupFile) { Invoke-CsRestore -BackupFile $BackupFile } else { Invoke-CsRestore }
