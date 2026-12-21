#requires -Version 5.1
<#
  Applies Services, Tweaks, Tasks and CS2 for real, restores them, and compares the PC before and after.
  Only for throwaway machines: it refuses to run outside CI. Network and Apps are left out, because one
  can drop the runner's connection and the other cannot be undone.
#>
$ErrorActionPreference = 'Stop'
if ($env:CI -ne 'true') { throw 'This test changes Windows for real. It only runs in CI.' }

$root = Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $root 'src\CSFPSOS.psm1') -Force -DisableNameChecking
$cfg = Get-CsProfile
$services = @($cfg.Services) + $cfg.UserServices + @($cfg.Groups | ForEach-Object { $_.Services; $_.UserServices })

function Get-Snapshot {
    $snap = [ordered]@{}
    foreach ($r in $cfg.Registry) {
        $key = Get-Item $r.Path -ErrorAction SilentlyContinue
        $snap["reg|$($r.Path)|$($r.Name)"] = if ($key -and $key.GetValueNames() -contains $r.Name) { "$($key.GetValueKind($r.Name)):$(@($key.GetValue($r.Name)) -join ',')" } else { 'absent' }
    }
    foreach ($s in $services) {
        $key = Get-Item "HKLM:\SYSTEM\CurrentControlSet\Services\$s" -ErrorAction SilentlyContinue
        $snap["svc|$s"] = if ($key) { "$($key.GetValue('Start'))/$($key.GetValue('UserServiceFlags'))" } else { 'absent' }
    }
    foreach ($t in Get-ScheduledTask) { $snap["task|$($t.TaskPath)$($t.TaskName)"] = [string]($t.State -ne 'Disabled') }
    $snap
}

function Compare-Snapshot($A, $B) { @($A.Keys | Where-Object { $A[$_] -ne $B[$_] }) }

$before = Get-Snapshot
Invoke-CsRun -Steps Services, Tweaks, Tasks, CS2
$applied = Get-Snapshot

$changed = Compare-Snapshot $before $applied
foreach ($kind in 'reg', 'svc', 'task') {
    $n = @($changed | Where-Object { $_ -like "$kind|*" }).Count
    Write-Host "changed ${kind}: $n"
    if (-not $n) { throw "Apply changed no $kind entry" }
}
$protected = @($cfg.Protected | Where-Object { (Get-Service -Name $_ -ErrorAction SilentlyContinue).StartType -eq 'Disabled' })
Write-Host "protected services that are disabled on this image: $($protected -join ', ')"

Invoke-CsRestore
$left = Compare-Snapshot $before (Get-Snapshot)
foreach ($k in $left) { Write-Host "NOT RESTORED $k : $($before[$k]) -> $((Get-Snapshot)[$k])" }
if ($left.Count) { throw "$($left.Count) entries differ after Restore" }
if (Get-ChildItem "$env:ProgramData\CS-FPS-OS\backup-*.json" -ErrorAction SilentlyContinue) { throw 'Restore left a backup behind' }
Write-Host "Round trip clean: $($changed.Count) changes applied and undone." -ForegroundColor Green
