# Stages Xcd into a folder named Xcd and publishes that folder.
# Publish-Module uses the folder name as the module name, so the repository root cannot be published.
# -WhatIf is forwarded only to Publish-Module. Staging still runs so the manifest can be validated.
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Repository,

    [string]$NuGetApiKey = 'local',

    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:DOTNET_NOLOGO = '1'
$env:DOTNET_SKIP_FIRST_TIME_EXPERIENCE = '1'

$sourceRoot = Split-Path -Path $PSScriptRoot -Parent
$stageParent = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath ('xcd-stage-' + [guid]::NewGuid().ToString('N'))
$stage = Join-Path -Path $stageParent -ChildPath 'Xcd'
try {
    New-Item -ItemType Directory -Path $stage | Out-Null

    Copy-Item -Path (Join-Path -Path $sourceRoot -ChildPath 'Xcd.psd1') -Destination $stage
    Copy-Item -Path (Join-Path -Path $sourceRoot -ChildPath 'Xcd.psm1') -Destination $stage
    Copy-Item -Path (Join-Path -Path $sourceRoot -ChildPath 'xcd.schema.json') -Destination $stage
    Copy-Item -Path (Join-Path -Path $sourceRoot -ChildPath 'Readme.md') -Destination (Join-Path -Path $stage -ChildPath 'README.md')
    Copy-Item -Path (Join-Path -Path $sourceRoot -ChildPath 'LICENSE') -Destination $stage

    $manifestPath = Join-Path -Path $stage -ChildPath 'Xcd.psd1'
    $info = Test-ModuleManifest -Path $manifestPath -ErrorAction Stop
    if (-not $info.ExportedFunctions.ContainsKey('xcd')) {
        throw "Staged manifest does not export xcd."
    }

    $licenseUri = $info.PrivateData.PSData.LicenseUri
    if ($licenseUri -and ($licenseUri -notmatch '^https?://')) {
        throw "LicenseUri must be an http(s) URL or omitted. Current value: $licenseUri"
    }

    Write-Verbose "Publishing $($info.Name) $($info.Version) from $stage to $Repository"
    # SkipAutomaticTags avoids a PowerShellGet 2.2.6 tag that embeds a local file path.
    Publish-Module -Path $stage -Repository $Repository -NuGetApiKey $NuGetApiKey -SkipAutomaticTags -WhatIf:$WhatIf -ErrorAction Stop
}
finally {
    if ($stageParent -and (Test-Path -LiteralPath $stageParent)) {
        Remove-Item -LiteralPath $stageParent -Recurse -Force -ErrorAction SilentlyContinue
    }
}
