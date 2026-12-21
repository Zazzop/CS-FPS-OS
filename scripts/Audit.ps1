#requires -Version 5.1
<# Read-only report: process count, RAM, detected hardware, displays, startup apps, network adapters, FACEIT readiness.
   -Save before            measures the background load for a minute and stores it (reboot and wait 5 minutes first)
   -Compare before,after   prints two of them side by side #>
[CmdletBinding()]
param([string]$Save, [string[]]$Compare, [int]$Windows = 12, [int]$Seconds = 5)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
if ($Save) { Save-CsSnapshot -Name $Save -Windows $Windows -Seconds $Seconds }
if ($Compare) {
    $names = @($Compare -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })   # "powershell -File" passes "a,b" as one text
    if ($names.Count -ne 2) { throw 'Give two names: -Compare before,after' }
    Compare-CsSnapshot -Before $names[0] -After $names[1]
}
if (-not $Save -and -not $Compare) { Get-CsAudit }
