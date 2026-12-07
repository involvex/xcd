[CmdletBinding()]
param(
    [switch]$Force,
    [switch]$NoProfile
)

$ErrorActionPreference = 'Stop'
Write-Host "xcd Installer" -ForegroundColor Cyan
Write-Host "=============" -ForegroundColor Cyan
Write-Host ""

# Check PowerShell version
if ($PSVersionTable.PSVersion.Major -lt 7) {
    Write-Warning "xcd requires PowerShell 7+. Current version: $($PSVersionTable.PSVersion)"
    Write-Host "Install PowerShell 7+ from: https://github.com/PowerShell/PowerShell" -ForegroundColor Yellow
    exit 1
}

$repoOwner = 'involvex'
$repoName = 'xcd'
$branch = 'main'
$baseUrl = "https://raw.githubusercontent.com/$repoOwner/$repoName/refs/heads/$branch"

# Current-user module directory for PowerShell 7+. $env:USERPROFILE is unset on Linux.
if ($IsWindows) {
    $userModules = Join-Path $HOME 'Documents\PowerShell\Modules'
}
else {
    $userModules = Join-Path $HOME '.local/share/powershell/Modules'
}
$modulePath = Join-Path $userModules 'Xcd'
$files = @('Xcd.psd1', 'Xcd.psm1', 'xcd.schema.json', 'Readme.md')

# A partial directory (a download that died after the folder was created) is not an install.
$installed = Test-Path -LiteralPath $modulePath
if ($installed) {
    foreach ($file in $files) {
        if (-not (Test-Path -LiteralPath (Join-Path $modulePath $file))) {
            $installed = $false
            break
        }
    }
}
if ($installed -and -not $Force) {
    Write-Host "xcd is already installed at: $modulePath" -ForegroundColor Yellow
    Write-Host "Use -Force to reinstall." -ForegroundColor Yellow
    exit 0
}

# Download into a temp directory. Replace the module folder only after every file is present.
Write-Host "Installing to: $modulePath" -ForegroundColor Green
Write-Host "Downloading module files..." -ForegroundColor Green
$stage = Join-Path ([System.IO.Path]::GetTempPath()) ('xcd-install-' + [guid]::NewGuid().ToString('N'))
$stageMoved = $false
New-Item -ItemType Directory -Path $stage -Force | Out-Null
try {
    foreach ($file in $files) {
        $url = "$baseUrl/$file"
        $dest = Join-Path $stage $file
        Write-Host "  $file..." -NoNewline
        try {
            Invoke-RestMethod -Uri $url -OutFile $dest -ErrorAction Stop
            Write-Host " OK" -ForegroundColor Green
        }
        catch {
            Write-Host " FAILED" -ForegroundColor Red
            throw "Failed to download ${file}: $($_.Exception.Message)"
        }
        if (-not (Test-Path -LiteralPath $dest) -or (Get-Item -LiteralPath $dest).Length -lt 1) {
            throw "Downloaded file is missing or empty: $file"
        }
    }

    $parent = Split-Path -Path $modulePath -Parent
    if (-not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $backup = $null
    if (Test-Path -LiteralPath $modulePath) {
        $backup = Join-Path $parent ('Xcd.previous-' + [guid]::NewGuid().ToString('N'))
        Move-Item -LiteralPath $modulePath -Destination $backup
    }
    try {
        Move-Item -LiteralPath $stage -Destination $modulePath
        $stageMoved = $true
    }
    catch {
        if ($backup -and -not (Test-Path -LiteralPath $modulePath)) {
            Move-Item -LiteralPath $backup -Destination $modulePath
            $backup = $null
        }
        throw
    }
    if ($backup -and (Test-Path -LiteralPath $backup)) {
        Remove-Item -LiteralPath $backup -Recurse -Force
    }
}
finally {
    if (-not $stageMoved -and (Test-Path -LiteralPath $stage)) {
        Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# Verify installation
Write-Host ""
Write-Host "Verifying installation..." -ForegroundColor Green
try {
    Import-Module $modulePath -Force -ErrorAction Stop
    $version = (Get-Module Xcd).Version
    Write-Host "  Module version: $version" -ForegroundColor Green
    Write-Host "  Module path: $modulePath" -ForegroundColor Green
}
catch {
    Write-Error "Failed to import module: $($_.Exception.Message)"
    exit 1
}

# Profile instructions
$profilePath = $PROFILE.CurrentUserAllHosts
$importLine = "Import-Module Xcd"

Write-Host ""
Write-Host "Installation complete!" -ForegroundColor Cyan
Write-Host ""

if (-not $NoProfile) {
    if (Test-Path $profilePath) {
        $profileContent = Get-Content $profilePath -Raw -ErrorAction SilentlyContinue
        if ($profileContent -notmatch [regex]::Escape($importLine)) {
            Write-Host "Add the following to your PowerShell profile ($profilePath):" -ForegroundColor Yellow
            Write-Host "  $importLine" -ForegroundColor Cyan
            Write-Host ""
            Write-Host "Or run this to append it automatically:" -ForegroundColor Yellow
            Write-Host "  Add-Content -Path `'$profilePath`' -Value `'$importLine`'" -ForegroundColor Cyan
        }
        else {
            Write-Host "xcd is already in your profile." -ForegroundColor Green
        }
    }
    else {
        Write-Host "No profile found at $profilePath" -ForegroundColor Yellow
        Write-Host "Create one and add:" -ForegroundColor Yellow
        Write-Host "  $importLine" -ForegroundColor Cyan
    }
}

Write-Host ""
Write-Host "Quick test:" -ForegroundColor Green
Write-Host "  xcd              # List current directory with git status" -ForegroundColor Cyan
Write-Host "  xcd -ShowConfig  # Show configuration" -ForegroundColor Cyan
Write-Host "  xcd -ShowScheme  # Print ~/.xcd.json JSON Schema" -ForegroundColor Cyan
Write-Host ""
Write-Host "Optional: Replace cd entirely" -ForegroundColor Yellow
Write-Host "  Set-Alias cd xcd" -ForegroundColor Cyan
