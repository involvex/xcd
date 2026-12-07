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
        $info.PrivateData.PSData.LicenseUri | Should -Be 'https://github.com/involvex/xcd/blob/main/LICENSE'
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

    It 'honors -Descending:$false when config sorts descending' {
        $dir = Join-Path $TestDrive 'sort-asc'
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Set-Content -Path (Join-Path $dir 'a.txt') -Value 'a' -Encoding utf8
        Set-Content -Path (Join-Path $dir 'b.txt') -Value 'b' -Encoding utf8
        $env:XCD_SORT_DESC = 'true'
        $env:XCD_GIT_STATUS = 'false'
        $env:XCD_LISTING_FORMAT = 'default'
        try {
            Set-Location $dir
            InModuleScope Xcd {
                $script:names = $null
                Mock Format-XcdDefaultView { $script:names = @($Items.Name) }
                xcd
                $script:names | Should -Be @('b.txt', 'a.txt')
                xcd -Descending:$false
                $script:names | Should -Be @('a.txt', 'b.txt')
            }
        }
        finally {
            Remove-Item Env:XCD_SORT_DESC -ErrorAction SilentlyContinue
            Remove-Item Env:XCD_GIT_STATUS -ErrorAction SilentlyContinue
            Remove-Item Env:XCD_LISTING_FORMAT -ErrorAction SilentlyContinue
        }
    }

    It 'lists the directory when TreeDepth is not a number' {
        $dir = Join-Path $TestDrive 'bad-depth'
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Set-Content -Path (Join-Path $dir 'a.txt') -Value 'a' -Encoding utf8
        $configPath = Join-Path $HOME '.xcd.json'
        $backupPath = Join-Path $TestDrive 'xcd-config-backup.json'
        $hadConfig = Test-Path -LiteralPath $configPath
        if ($hadConfig) {
            Copy-Item -LiteralPath $configPath -Destination $backupPath
        }
        $env:XCD_GIT_STATUS = 'false'
        Remove-Item Env:XCD_LISTING_FORMAT -ErrorAction SilentlyContinue
        Remove-Item Env:XCD_TREE_DEPTH -ErrorAction SilentlyContinue
        try {
            Set-Content -LiteralPath $configPath -Value '{"ListingFormat":"tree","TreeDepth":"nope"}' -Encoding utf8
            Set-Location $dir
            Mock Format-XcdTreeView -ModuleName Xcd { }
            xcd
            Should -Invoke Format-XcdTreeView -ModuleName Xcd -ParameterFilter { $Config.TreeDepth -eq 1 } -Times 1 -Exactly
        }
        finally {
            if ($hadConfig) {
                Move-Item -LiteralPath $backupPath -Destination $configPath -Force
            }
            else {
                Remove-Item -LiteralPath $configPath -Force -ErrorAction SilentlyContinue
            }
            Remove-Item Env:XCD_GIT_STATUS -ErrorAction SilentlyContinue
        }
    }

    It 'does not use zoxide jump when the target path already exists' {
        $dir = Join-Path $TestDrive 'jump-exists'
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        $env:XCD_JUMP_ENABLED = 'true'
        try {
            Set-Location $TestDrive
            Mock Invoke-XcdZoxideJump -ModuleName Xcd { throw 'zoxide jump should not run for an existing path' }
            xcd 'jump-exists'
            Should -Invoke Invoke-XcdZoxideJump -ModuleName Xcd -Times 0 -Exactly
            (Get-Location).ProviderPath | Should -Be ([System.IO.Path]::GetFullPath($dir))
        }
        finally {
            Remove-Item Env:XCD_JUMP_ENABLED -ErrorAction SilentlyContinue
            if ($script:originalLocation) {
                Set-Location -LiteralPath $script:originalLocation.Path
            }
        }
    }

    It 'uses zoxide jump only when the target is not an existing path' {
        $env:XCD_JUMP_ENABLED = 'true'
        $jumpDir = Join-Path $TestDrive 'zoxide-target'
        New-Item -ItemType Directory -Path $jumpDir -Force | Out-Null
        try {
            Set-Location $TestDrive
            Mock Invoke-XcdZoxideJump -ModuleName Xcd {
                param($Query)
                $Query | Should -Be 'not-a-real-folder-name'
                Set-Location -LiteralPath $jumpDir
            }
            xcd 'not-a-real-folder-name'
            Should -Invoke Invoke-XcdZoxideJump -ModuleName Xcd -Times 1 -Exactly
            (Get-Location).ProviderPath | Should -Be ([System.IO.Path]::GetFullPath($jumpDir))
        }
        finally {
            Remove-Item Env:XCD_JUMP_ENABLED -ErrorAction SilentlyContinue
            if ($script:originalLocation) {
                Set-Location -LiteralPath $script:originalLocation.Path
            }
        }
    }

    It 'does not jump when JumpEnabled is false' {
        $env:XCD_JUMP_ENABLED = 'false'
        try {
            Set-Location $TestDrive
            Mock Invoke-XcdZoxideJump -ModuleName Xcd { throw 'jump should be disabled' }
            $code = xcd 'missing-path-xyz' -ErrorAction SilentlyContinue
            $code | Should -Be 1
            Should -Invoke Invoke-XcdZoxideJump -ModuleName Xcd -Times 0 -Exactly
        }
        finally {
            Remove-Item Env:XCD_JUMP_ENABLED -ErrorAction SilentlyContinue
            if ($script:originalLocation) {
                Set-Location -LiteralPath $script:originalLocation.Path
            }
        }
    }

    It 'prints an install hint when zoxide is missing' {
        try {
            InModuleScope Xcd {
                $script:jumpHostText = [System.Text.StringBuilder]::new()
                Mock Get-Command { return $null }
                Mock Write-Host {
                    param([object]$Object)
                    [void]$script:jumpHostText.Append([string]$Object)
                }
                $code = Invoke-XcdZoxideJump -Query 'foo'
                $code | Should -Be 1
                $script:jumpHostText.ToString() | Should -Match 'zoxide is not installed'
            }
        }
        finally {
            if ($script:originalLocation) {
                Set-Location -LiteralPath $script:originalLocation.Path
            }
        }
    }

    It 'uses interactive zoxide query when JumpTool is fzf' {
        $env:XCD_JUMP_ENABLED = 'true'
        $env:XCD_JUMP_TOOL = 'fzf'
        $jumpDir = Join-Path $TestDrive 'fzf-target'
        New-Item -ItemType Directory -Path $jumpDir -Force | Out-Null
        try {
            Set-Location $TestDrive
            Mock Get-Command -ModuleName Xcd {
                param($Name)
                if ($Name -in @('zoxide', 'fzf')) {
                    return [PSCustomObject]@{ Name = $Name; CommandType = 'Application' }
                }
                return $null
            }
            Mock Resolve-XcdZoxideDestination -ModuleName Xcd {
                param($Query, $Interactive)
                $Interactive | Should -Be $true
                $Query | Should -Be 'search terms'
                return $jumpDir
            }
            xcd 'search terms'
            (Get-Location).ProviderPath | Should -Be ([System.IO.Path]::GetFullPath($jumpDir))
        }
        finally {
            Remove-Item Env:XCD_JUMP_ENABLED -ErrorAction SilentlyContinue
            Remove-Item Env:XCD_JUMP_TOOL -ErrorAction SilentlyContinue
            if ($script:originalLocation) {
                Set-Location -LiteralPath $script:originalLocation.Path
            }
        }
    }

    It 'keeps git status for arrow names, non-ascii names, and nested tree paths' {
        $repo = Join-Path $TestDrive 'names'
        $nested = Join-Path $repo 'nested'
        New-Item -ItemType Directory -Path $nested -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $repo 'keep.txt') -Value 'k' -Encoding utf8
        Set-Content -LiteralPath (Join-Path $nested 'a.txt') -Value 'a' -Encoding utf8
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
        # Windows file names cannot contain ">". The arrow case still runs on Linux.
        if ($IsWindows) {
            Remove-Item Env:XCD_TEST_ARROW -ErrorAction SilentlyContinue
        }
        else {
            $env:XCD_TEST_ARROW = '1'
            Set-Content -LiteralPath (Join-Path $repo 'a -> b.txt') -Value 'arrow' -Encoding utf8
        }
        Set-Content -LiteralPath (Join-Path $repo 'café.txt') -Value 'cafe' -Encoding utf8
        Set-Content -LiteralPath (Join-Path $nested 'a.txt') -Value 'changed' -Encoding utf8
        git -C $repo mv -- keep.txt renamed.txt
        $env:XCD_GIT_STATUS = 'true'
        $env:XCD_LISTING_FORMAT = 'default'
        try {
            Set-Location $repo
            InModuleScope Xcd {
                $script:captured = $null
                Mock Format-XcdDefaultView { $script:captured = $GitStatus }
                xcd
                if ($env:XCD_TEST_ARROW -eq '1') { $script:captured['a -> b.txt'] | Should -Be '??' }
                $script:captured['café.txt'] | Should -Be '??'
                $script:captured['nested'] | Should -Match 'M'
                $script:captured['renamed.txt'] | Should -Match 'R'
                $script:captured.ContainsKey('keep.txt') | Should -BeFalse
            }
            InModuleScope Xcd {
                $script:captured = $null
                Mock Format-XcdTreeView { $script:captured = $GitStatus }
                xcd -Format tree
                $script:captured['nested/a.txt'] | Should -Match 'M'
                $script:captured.ContainsKey('nested') | Should -BeFalse
                if ($env:XCD_TEST_ARROW -eq '1') { $script:captured['a -> b.txt'] | Should -Be '??' }
            }
        }
        finally {
            if ($script:originalLocation) {
                Set-Location -LiteralPath $script:originalLocation.Path
            }
            Clear-XcdReadOnly -Path $repo
            Remove-Item Env:XCD_GIT_STATUS -ErrorAction SilentlyContinue
            Remove-Item Env:XCD_LISTING_FORMAT -ErrorAction SilentlyContinue
            Remove-Item Env:XCD_TEST_ARROW -ErrorAction SilentlyContinue
        }
    }
}
