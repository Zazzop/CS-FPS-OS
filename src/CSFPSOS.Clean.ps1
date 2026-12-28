# CS-FPS-OS cleanup: old temp files, the DNS cache and, only when asked, the shader caches.
#  * Shader caches PREVENT stutter: they hold what the graphics driver has already compiled. Emptying them helps when they are
#    broken or left over from an old driver; after it the game stutters MORE until everything is compiled again.
#  * This deletes as administrator inside folders a normal program can write to. So the folders are fixed (never taken from
#    %TEMP%), and links are never followed: a planted link must not lead the deletion somewhere else.

# Deletes files older than $Before inside $Folder, then the folders that are empty. $Folder itself stays.
function Clear-CsFolder([string]$Folder, [datetime]$Before, [switch]$DryRun) {
    $r = [pscustomobject]@{ Files = 0; Bytes = [long]0; Kept = 0 }
    $isLink = { param($Item) [bool]($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) }
    $walk = {
        param([IO.DirectoryInfo]$Dir)
        $Dir.Refresh()
        if (-not $Dir.Exists -or (& $isLink $Dir)) { return }
        $items = try { $Dir.GetFileSystemInfos() } catch { $r.Kept++; return }
        foreach ($i in $items) {
            if (& $isLink $i) { $r.Kept++; continue }
            if ($i -is [IO.DirectoryInfo]) {
                & $walk $i
                # Not recursive: fails, as it should, when something is left inside.
                if (-not $DryRun -and $i.CreationTime -lt $Before) { try { $i.Delete() } catch { Write-Verbose "$($i.Name): not empty" } }
                continue
            }
            # Installers unpack files with old dates: the day they arrived here counts too.
            if ($i.LastWriteTime -ge $Before -or $i.CreationTime -ge $Before) { $r.Kept++; continue }
            $size = $i.Length
            if (-not $DryRun) { try { $i.Delete() } catch { $r.Kept++; continue } }   # in use
            $r.Files++; $r.Bytes += $size
        }
    }
    & $walk (New-Object IO.DirectoryInfo $Folder)
    $r
}

function Get-CsTempFolders {
    $local = [Environment]::GetFolderPath('LocalApplicationData')
    if ($local) { [pscustomobject]@{ Name = 'Temp files of this account'; Path = Join-Path $local 'Temp' } }
    if (Test-CsAdmin) { [pscustomobject]@{ Name = 'Temp files of Windows'; Path = Join-Path ([Environment]::GetFolderPath('Windows')) 'Temp' } }
}

function Get-CsShaderFolders {
    $local = [Environment]::GetFolderPath('LocalApplicationData')
    if (-not $local) { return }
    $low = Join-Path (Split-Path -Parent $local) 'LocalLow'
    # NVIDIA has moved its cache more than once, and old drivers leave theirs behind.
    foreach ($x in @(
            @('NVIDIA (DirectX)', "$local\NVIDIA\DXCache"), @('NVIDIA (OpenGL, Vulkan)', "$local\NVIDIA\GLCache"),
            @('NVIDIA (DirectX, LocalLow)', "$low\NVIDIA\DXCache"), @('NVIDIA (per driver version)', "$low\NVIDIA\PerDriverVersion"),
            @('AMD (DirectX)', "$local\AMD\DxCache"), @('AMD (DirectX 12)', "$local\AMD\DxcCache"), @('AMD (DirectX, LocalLow)', "$low\AMD\DxCache"),
            @('Intel', "$low\Intel\ShaderCache"), @('Windows (DirectX)', "$local\D3DSCache"))) {
        [pscustomobject]@{ Name = $x[0]; Path = $x[1] }
    }
    foreach ($lib in Get-CsSteamLibraries) { [pscustomobject]@{ Name = 'Steam (CS2)'; Path = [IO.Path]::Combine($lib, 'steamapps\shadercache\730') } }
}

function Format-CsSize([long]$Bytes) { if ($Bytes -ge 1GB) { '{0:N1} GB' -f ($Bytes / 1GB) } else { '{0:N0} MB' -f ($Bytes / 1MB) } }

function Invoke-CsClean {
    <#
      Temp files older than a day and the DNS cache. -Shaders: also the shader caches of the graphics card, Windows and CS2.
      Cannot be undone; nothing here holds settings or saved games. -Preview only counts.
    #>
    [CmdletBinding()] param([switch]$Shaders, [switch]$Preview)
    if ($Preview) { Write-Host "`n  PREVIEW: nothing will be deleted." -ForegroundColor Magenta }
    $other = Get-CsUserMismatch
    if ($other) { Write-Bad "Signed in as $other, but this runs as another account: only the files of this account are cleaned." }
    $clear = {
        param($Folders, [datetime]$Before)
        $total = [long]0
        foreach ($f in $Folders) {
            if (-not [IO.Directory]::Exists($f.Path)) { continue }
            $r = Clear-CsFolder $f.Path $Before -DryRun:$Preview
            $total += $r.Bytes
            Write-Ok "$($f.Name): $($r.Files) files, $(Format-CsSize $r.Bytes)$(if ($r.Kept) { " ($($r.Kept) kept: new, in use or a link)" })"
        }
        Write-Host "  $(if ($Preview) { 'Would free' } else { 'Freed' }) $(Format-CsSize $total)" -ForegroundColor White
    }

    Write-Step 'Temp files older than a day'
    & $clear @(Get-CsTempFolders) (Get-Date).AddDays(-1)

    Write-Step 'DNS cache'
    if ($Preview) { Write-Ok 'empty the DNS cache' }
    else {
        try { Clear-DnsClientCache -ErrorAction Stop; Write-Ok 'emptied (it helps when a site or server moved; it does not change your ping)' }
        catch { Write-Bad "DNS cache: $(Get-CsErrorText $_)" }
    }

    if (-not $Shaders) { return }
    Write-Step 'Shader caches (all games, not only CS2: the driver does not keep them apart)'
    if (@(Get-Process -Name 'cs2' -ErrorAction SilentlyContinue).Count) { Write-Bad 'CS2 is running. Close it and run this again; the shader caches were left alone.'; return }
    & $clear @(Get-CsShaderFolders) ([datetime]::MaxValue)
    Write-Host '  CS2 stutters MORE at first. Restart, then play a few maps against bots or deathmatch before a ranked match.' -ForegroundColor Yellow
    Write-Host '  NVIDIA Control Panel > Manage 3D settings > Shader Cache Size: 10 GB or more keeps the cache from running full.' -ForegroundColor DarkGray
}
