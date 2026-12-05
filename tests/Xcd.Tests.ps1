BeforeAll {
    function script:Clear-XcdReadOnly {
        param([string]$Path)
        if (-not $Path -or -not (Test-Path -LiteralPath $Path)) {
            return
        }
        # git marks .git/objects as read-only. [IO.Directory]::Delete on Windows
        # refuses those files, so Pester cannot remove TestDrive.
        $readOnly = [System.IO.FileAttributes]::ReadOnly
        Get-ChildItem -LiteralPath $Path -Force -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Attributes -band $readOnly) {
                $_.Attributes = $_.Attributes -band (-bnot $readOnly)
            }
        }
    }

    $script:originalLocation = Get-Location
    $script:manifestPath = (Resolve-Path (Join-Path $PSScriptRoot '../Xcd.psd1')).Path
    Import-Module $script:manifestPath -Force
}

AfterAll {
    if ($script:originalLocation) {
        Set-Location -LiteralPath $script:originalLocation.Path
        if ($script:originalLocation.Provider.Name -eq 'FileSystem') {
            [Environment]::CurrentDirectory = $script:originalLocation.ProviderPath
        }
    }
    Clear-XcdReadOnly -Path $TestDrive
    Remove-Module Xcd -Force -ErrorAction SilentlyContinue
}

Describe 'manifest' {
    It 'passes Test-ModuleManifest and exports xcd' {
        $info = Test-ModuleManifest -Path $script:manifestPath -ErrorAction Stop
        $info.Name | Should -Be 'Xcd'
        $info.Version | Should -Be '1.1.1'
        $info.Author | Should -Be 'involvex'
        $info.Guid | Should -Be 'e7c6cb2c-55cc-4d5e-a94b-53d73ac0dfc1'
        $info.Guid | Should -Not -Be 'a1b2c3d4-e5f6-7890-abcd-ef1234567890'
        $info.PowerShellVersion | Should -Be '7.0'
        $info.CompatiblePSEditions | Should -Contain 'Core'
        $info.RootModule | Should -Be 'Xcd.psm1'
        @($info.ExportedFunctions.Keys) | Should -Be @('xcd')
        $info.PrivateData.PSData.ProjectUri | Should -Be 'https://github.com/involvex/xcd'
        $info.PrivateData.PSData.LicenseUri | Should -BeNullOrEmpty
    }
}

Describe 'xcd' {
    BeforeEach {
        $env:XCD_LISTING_FORMAT = $null
        $env:XCD_GIT_STATUS = $null
        Remove-Item Env:XCD_LISTING_FORMAT -ErrorAction SilentlyContinue
        Remove-Item Env:XCD_GIT_STATUS -ErrorAction SilentlyContinue
    }

    It 'imports and has comment-based help' {
        Get-Command xcd -Module Xcd | Should -Not -BeNullOrEmpty
        (Get-Help xcd).Synopsis | Should -Match 'extended cd'
    }

    It 'changes the caller location for a directory, including an unquoted path with spaces' {
        $parent = Join-Path $TestDrive 'nav'
        $dest = Join-Path $parent 'sub dir'
        New-Item -ItemType Directory -Path $dest -Force | Out-Null
        Set-Location $parent
        xcd 'sub dir'
        (Get-Location).ProviderPath | Should -Be ([System.IO.Path]::GetFullPath($dest))
    }

    It 'prints a text file instead of changing location' {
        $dir = Join-Path $TestDrive 'files'
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        $file = Join-Path $dir 'note.txt'
        Set-Content -Path $file -Value 'HELLO_XCD_FILE' -NoNewline -Encoding utf8
        Set-Location $dir
        $before = (Get-Location).ProviderPath
        $output = xcd $file
        $output | Should -Be 'HELLO_XCD_FILE'
        (Get-Location).ProviderPath | Should -Be $before
    }

    It 'shows config without throwing' {
        Set-Location $TestDrive
        { xcd -ShowConfig } | Should -Not -Throw
    }

    It 'uses XCD_LISTING_FORMAT when -Format is omitted' {
        $dir = Join-Path $TestDrive 'listing'
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Set-Content -Path (Join-Path $dir 'a.txt') -Value 'a' -Encoding utf8
        $env:XCD_LISTING_FORMAT = 'tree'
        $env:XCD_GIT_STATUS = 'false'
        try {
            Set-Location $dir
            Mock Format-XcdTreeView -ModuleName Xcd { }
            Mock Format-XcdDefaultView -ModuleName Xcd { throw 'default listing was used' }
            xcd
            Should -Invoke Format-XcdTreeView -ModuleName Xcd -Times 1 -Exactly
        }
        finally {
            Remove-Item Env:XCD_LISTING_FORMAT -ErrorAction SilentlyContinue
            Remove-Item Env:XCD_GIT_STATUS -ErrorAction SilentlyContinue
        }
    }

    It 'lets -Format override XCD_LISTING_FORMAT' {
        $dir = Join-Path $TestDrive 'listing-flag'
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Set-Content -Path (Join-Path $dir 'a.txt') -Value 'a' -Encoding utf8
        $env:XCD_LISTING_FORMAT = 'tree'
        $env:XCD_GIT_STATUS = 'false'
        try {
            Set-Location $dir
            Mock Format-XcdLongView -ModuleName Xcd { }
            Mock Format-XcdTreeView -ModuleName Xcd { throw 'tree listing was used' }
            xcd -Format long
            Should -Invoke Format-XcdLongView -ModuleName Xcd -Times 1 -Exactly
        }
        finally {
            Remove-Item Env:XCD_LISTING_FORMAT -ErrorAction SilentlyContinue
            Remove-Item Env:XCD_GIT_STATUS -ErrorAction SilentlyContinue
        }
    }

    It 'reports git status from a subdirectory of a repository' {
        $repo = Join-Path $TestDrive 'repo'
        $nested = Join-Path $repo 'nested'
        New-Item -ItemType Directory -Path $nested -Force | Out-Null
        Set-Content -Path (Join-Path $nested 'a.txt') -Value 'a' -Encoding utf8
        $env:GIT_AUTHOR_NAME = 'xcd-test'
        $env:GIT_AUTHOR_EMAIL = 'xcd-test@example.com'
        $env:GIT_COMMITTER_NAME = 'xcd-test'
        $env:GIT_COMMITTER_EMAIL = 'xcd-test@example.com'
        Push-Location $repo
        try {
            git init -q
            git add .
            git commit -qm 'init'
        }
        finally {
            Pop-Location
        }
        Set-Content -Path (Join-Path $nested 'a.txt') -Value 'changed' -Encoding utf8
        $env:XCD_GIT_STATUS = 'true'
        $env:XCD_LISTING_FORMAT = 'default'
        try {
            Set-Location $nested
            InModuleScope Xcd {
                $script:captured = $null
                Mock Format-XcdDefaultView { $script:captured = $GitStatus }
                xcd
                $script:captured | Should -Not -BeNullOrEmpty
                $script:captured['a.txt'] | Should -Match 'M'
            }
        }
        finally {
            if ($script:originalLocation) {
                Set-Location -LiteralPath $script:originalLocation.Path
            }
            Clear-XcdReadOnly -Path $repo
            Remove-Item Env:XCD_GIT_STATUS -ErrorAction SilentlyContinue
            Remove-Item Env:XCD_LISTING_FORMAT -ErrorAction SilentlyContinue
        }
    }
}
