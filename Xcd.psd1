@{
    RootModule        = 'Xcd.psm1'
    ModuleVersion     = '1.2.0'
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
            LicenseUri   = 'https://github.com/involvex/xcd/blob/main/LICENSE'
            ReleaseNotes = @'
1.2.0
- Track directory visits in ~/.xcd_history.json with frecency scoring.
- xcd -Recent / -ClearHistory; optional Recent block before empty listings.
- Config: TrackHistory, HistorySize, ShowRecentOnEmpty, RecentCount (+ XCD_* overrides).

1.1.2
- Ship xcd.schema.json for ~/.xcd.json editor validation.
- Add xcd -ShowScheme to print the config schema.

1.1.1
- Directory listing options from ~/.xcd.json and XCD_* apply when those flags are omitted.
- Git status works in a subdirectory of a repository, not only in the repo root.
- Tab completion lists image and video files.
- Module manifest can be packed with Publish-Module. MIT license and LicenseUri for the Gallery.

1.1.0
- Terminal video playback (mpv, then bun-terminal-media-player, then the OS default).
- Environment variables override ~/.xcd.json.
'@
        }
    }
}
