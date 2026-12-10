#requires -Version 5.1
#requires -RunAsAdministrator
<# Disables telemetry / updater scheduled tasks and every startup app except Steam, FACEIT, Discord, TeamSpeak and driver software. #>
param()
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Invoke-CsRun -Steps Tasks
