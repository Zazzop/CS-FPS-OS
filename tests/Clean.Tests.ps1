# Cleanup. Deletes only inside TestDrive. Run: Invoke-Pester .\tests

BeforeAll {
    $root = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src\CSFPSOS.psm1') -Force -DisableNameChecking
    function New-OldFile([string]$Path, [int]$Days = 5) {
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
        [IO.File]::WriteAllText($Path, 'x' * 100)
        $d = (Get-Date).AddDays(-$Days); [IO.File]::SetCreationTime($Path, $d); [IO.File]::SetLastWriteTime($Path, $d)
    }
}

Describe 'Clear-CsFolder' {
    BeforeEach {
        $base = Join-Path (Get-Item 'TestDrive:\').FullName ([guid]::NewGuid().ToString('N')); $temp = "$base\temp"
        New-OldFile "$temp\old.tmp"; New-OldFile "$temp\sub\deep\old.tmp"; New-OldFile "$temp\new.tmp" 0
        [IO.Directory]::SetCreationTime("$temp\sub\deep", (Get-Date).AddDays(-5)); [IO.Directory]::SetCreationTime("$temp\sub", (Get-Date).AddDays(-5))
    }
    It 'deletes old files and empty folders, keeps new files and the folder itself' {
        $r = InModuleScope CSFPSOS -Parameters @{ T = $temp } { param($T) Clear-CsFolder $T (Get-Date).AddDays(-1) }
        $r.Files | Should -Be 2; $r.Bytes | Should -Be 200; $r.Kept | Should -Be 1
        "$temp\sub" | Should -Not -Exist; "$temp\new.tmp" | Should -Exist
    }
    It 'keeps a freshly unpacked file with an old date' {
        New-OldFile "$temp\setup.dll"; [IO.File]::SetCreationTime("$temp\setup.dll", (Get-Date))
        [void](InModuleScope CSFPSOS -Parameters @{ T = $temp } { param($T) Clear-CsFolder $T (Get-Date).AddDays(-1) })
        "$temp\setup.dll" | Should -Exist
    }
    It 'never follows a link, inside the folder or as the folder' {
        New-OldFile "$base\precious\save.dat"
        [void](New-Item -ItemType Junction -Path "$temp\link" -Target "$base\precious"); [void](New-Item -ItemType Junction -Path "$base\root" -Target "$base\precious")
        InModuleScope CSFPSOS -Parameters @{ T = $temp; R = "$base\root" } { param($T, $R) [void](Clear-CsFolder $T ([datetime]::MaxValue)); (Clear-CsFolder $R ([datetime]::MaxValue)).Files | Should -Be 0 }
        "$base\precious\save.dat" | Should -Exist
    }
    It 'skips a file in use and goes on' {
        $lock = [IO.File]::Open("$temp\old.tmp", 'Open', 'Read', 'None')
        try { $r = InModuleScope CSFPSOS -Parameters @{ T = $temp } { param($T) Clear-CsFolder $T (Get-Date).AddDays(-1) } } finally { $lock.Dispose() }
        $r.Files | Should -Be 1; "$temp\old.tmp" | Should -Exist
    }
    It 'a dry run counts the same and deletes nothing' {
        (InModuleScope CSFPSOS -Parameters @{ T = $temp } { param($T) Clear-CsFolder $T (Get-Date).AddDays(-1) -DryRun }).Files | Should -Be 2
        "$temp\old.tmp" | Should -Exist; "$temp\sub\deep\old.tmp" | Should -Exist
    }
}

Describe 'Invoke-CsClean' {
    BeforeEach {
        Mock -ModuleName CSFPSOS Clear-CsFolder { [pscustomobject]@{ Files = 1; Bytes = 1MB; Kept = 0 } }
        Mock -ModuleName CSFPSOS Clear-DnsClientCache { }
        Mock -ModuleName CSFPSOS Get-CsTempFolders { [pscustomobject]@{ Name = 't'; Path = $env:SystemRoot } }
        Mock -ModuleName CSFPSOS Get-CsShaderFolders { [pscustomobject]@{ Name = 's'; Path = $env:ProgramFiles } }
        Mock -ModuleName CSFPSOS Get-Process { }
    }
    It 'leaves the shader caches alone unless asked' {
        Invoke-CsClean 6>$null
        Should -Invoke Clear-CsFolder -ModuleName CSFPSOS -Times 1 -Exactly; Should -Invoke Clear-DnsClientCache -ModuleName CSFPSOS -Times 1 -Exactly
    }
    It 'cleans them with -Shaders, but not while CS2 runs' {
        Invoke-CsClean -Shaders 6>$null; Should -Invoke Clear-CsFolder -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $Folder -eq $env:ProgramFiles }
        Mock -ModuleName CSFPSOS Get-Process { [pscustomobject]@{ Name = 'cs2' } }
        Invoke-CsClean -Shaders 6>$null; Should -Invoke Clear-CsFolder -ModuleName CSFPSOS -Times 1 -Exactly -ParameterFilter { $Folder -eq $env:ProgramFiles }
    }
    It 'a preview only counts' {
        Invoke-CsClean -Shaders -Preview 6>$null
        Should -Invoke Clear-DnsClientCache -ModuleName CSFPSOS -Times 0 -Exactly; Should -Invoke Clear-CsFolder -ModuleName CSFPSOS -Times 0 -Exactly -ParameterFilter { -not $DryRun }
    }
    It 'is not part of Apply ALL' { Get-Content (Join-Path $root 'scripts\All.ps1') -Raw | Should -Not -Match 'Clean' }
}

Describe 'Folders' {
    It 'every folder is a full path to a temp or cache folder' {
        InModuleScope CSFPSOS {
            Mock Get-CsSteamLibraries { 'D:\SteamLibrary' }
            foreach ($f in @(Get-CsTempFolders) + @(Get-CsShaderFolders)) { $f.Path | Should -Match '^[A-Z]:\\.+\\(Temp|DXCache|GLCache|DxcCache|PerDriverVersion|ShaderCache|D3DSCache|shadercache\\730)$' }
        }
    }
}
