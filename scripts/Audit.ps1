#requires -Version 5.1
<#
  Read-only report: process count, RAM, detected hardware, graphics, network adapters, FACEIT readiness.
    Audit.ps1                                               print it
    Audit.ps1 -Html -Json [-OutputFolder <folder>]          also save report files (default: Desktop)
    Audit.ps1 -Compare <before.json> [-With <after.json>]   compare with this PC now, or with a second report
#>
[CmdletBinding(DefaultParameterSetName = 'Report')]
param(
    [Parameter(ParameterSetName = 'Report')][switch]$Html,
    [Parameter(ParameterSetName = 'Report')][switch]$Json,
    [Parameter(ParameterSetName = 'Report')][string]$OutputFolder,
    [Parameter(ParameterSetName = 'Compare', Mandatory)][string]$Compare,
    [Parameter(ParameterSetName = 'Compare')][string]$With
)
Import-Module (Join-Path $PSScriptRoot '..\src\CSFPSOS.psm1') -Force -DisableNameChecking
Get-CsAudit @PSBoundParameters
