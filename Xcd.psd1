# LicenseUri is omitted on purpose. There is no LICENSE file yet.
# Do not set LicenseUri until the owner chooses a license and adds a real https URL.
@{
    RootModule        = 'Xcd.psm1'
    ModuleVersion     = '1.1.1'
    GUID              = 'e7c6cb2c-55cc-4d5e-a94b-53d73ac0dfc1'
    Author            = 'involvex'
    Description       = 'Smart directory navigation and file viewing (extended cd)'
    PowerShellVersion = '7.0'
    CompatiblePSEditions = @('Core')
    FunctionsToExport = @('xcd')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags         = @('cd', 'navigation', 'directory', 'markdown', 'git', 'pwsh')
            ProjectUri   = 'https://github.com/involvex/xcd'
            ReleaseNotes = @'
1.1.1
- Directory listing options from ~/.xcd.json and XCD_* apply when those flags are omitted.
- Git status works in a subdirectory of a repository, not only in the repo root.
- Tab completion lists image and video files.
- Module manifest can be packed with Publish-Module. LicenseUri is unset until a license is chosen.

1.1.0
- Terminal video playback (mpv, then bun-terminal-media-player, then the OS default).
- Environment variables override ~/.xcd.json.
'@
        }
    }
}
