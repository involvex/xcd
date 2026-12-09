# xcd - Smart Directory Navigation

Extended `cd` for PowerShell with intelligent file handling, markdown/image viewing, and git-aware directory listings.

## Features

- **Smart navigation**: `xcd` with no args lists directory, directory paths `cd` into them
- **File viewing**: Markdown (glow/mdcat/bat), images (catimg), video (mpv / bun-terminal-media-player), code (bat syntax highlight)
- **Path expansion**: `~`, `$env:VAR`, relative paths, spaces without quotes
- **Git awareness**: Shows git status (clean/modified/untracked) in directory listings
- **Enhanced listings**: Multiple formats (default, long, tree, columns), sorting, human-readable sizes, color schemes
- **Configurable**: Persistent `~/.xcd.json` + environment variable overrides
- **Optional fuzzy jump**: When enabled, `zoxide` resolves unknown path tokens to a directory (existing paths always win)
- **Recent directories**: Tracks visits in `~/.xcd_history.json` (frecency); `xcd -Recent`, optional Recent block on empty `xcd`
- **Tab completion**: Directories, `.md` files, image/video files, and parameter names
- **Full help**: `Get-Help xcd` with examples

## Installation

Requires PowerShell 7.0 or newer on Windows, Linux, or macOS. `xcd` changes the directory of the session that imports it. A separate program cannot do that to your current shell, so the module is installed from the PowerShell Gallery (after the first publish) or by copying the module files onto `PSModulePath`.

```powershell
Install-Module Xcd -Scope CurrentUser
```

PowerShell loads `xcd` the first time you run it. To also replace `cd`, add this to `$PROFILE`:

```powershell
Import-Module Xcd
Set-Alias cd xcd
```

Until that Gallery package exists, install from this repository:

```powershell
irm "https://raw.githubusercontent.com/involvex/xcd/refs/heads/main/install.ps1" | iex
```

The script copies `Xcd.psd1`, `Xcd.psm1`, and `Readme.md` to the current-user module directory: `Documents\PowerShell\Modules\Xcd` on Windows, and `~/.local/share/powershell/Modules/Xcd` on Linux and macOS.

Manual copy from a clone:

```powershell
$dest = if ($IsWindows) {
    Join-Path $HOME 'Documents\PowerShell\Modules\Xcd'
} else {
    Join-Path $HOME '.local/share/powershell/Modules/Xcd'
}
New-Item -ItemType Directory -Path $dest -Force | Out-Null
Copy-Item Xcd.psd1, Xcd.psm1 -Destination $dest
Import-Module Xcd -Force
```

Development import from a clone:

```powershell
Import-Module .\Xcd.psd1 -Force
```

## Releasing

Publishing is a manual step. The `Publish PowerShell Gallery` workflow runs only from the Actions tab. It does not run on push or on a tag.

1. The repository includes an MIT `LICENSE` and `Xcd.psd1` sets `PrivateData.PSData.LicenseUri` to its public URL on the default branch.
2. Bump `ModuleVersion` if that version is already on the Gallery. The Gallery rejects a second upload of the same version.
3. Create an API key at https://www.powershellgallery.com/account/apikeys and store it as the repository secret `PSGALLERY_API_KEY`.
4. Actions → Publish PowerShell Gallery → Run workflow, with the branch set to the default branch. The workflow stops if another ref is selected, and it publishes the default branch.
5. Confirm https://www.powershellgallery.com/packages/Xcd .

`packaging/Publish-Xcd.ps1` stages `Xcd.psd1`, `Xcd.psm1`, `README.md`, and `LICENSE` into a folder named `Xcd`. `Publish-Module` uses that folder name as the module name. Do not point it at the repository root.

Listing flags (`-Format`, `-Long`, `-Tree`, `-Sort`, and the size switches) apply to the current directory. `xcd some\path -Format tree` is not a valid parameter combination; a directory path changes location.

## Usage

```powershell
# Directory listing with git status
xcd
xcd ~
xcd ./src

# Enhanced directory listings
xcd -Format tree              # Tree view (depth 1 by default)
xcd -Format tree -Depth 3     # Tree view with custom depth
xcd -Format long              # Detailed listing (ls -l style)
xcd -Format columns           # Column layout
xcd -Sort Size -Descending    # Sort by size, largest first
xcd -Sort Time                # Sort by modification time
xcd -Sort Type                # Directories first, then files
xcd -Long                     # Shortcut for -Format long
xcd -Tree                     # Shortcut for -Format tree
xcd -NoSizes                  # Hide file sizes

# Navigate (like cd)
xcd ~/projects/my-app
xcd ..
xcd myproj            # With JumpEnabled + zoxide: fuzzy jump when myproj is not a path

# Fuzzy jump (optional, requires zoxide)
# Set "JumpEnabled": true in ~/.xcd.json or $env:XCD_JUMP_ENABLED = 'true'
xcd src backend       # zoxide query -- src backend

# Recent directories (default on; stored in ~/.xcd_history.json)
xcd -Recent           # Top paths by frecency (visits / (1 + age days))
xcd -ClearHistory     # Reset history file
# Empty xcd also prints a compact Recent block when ShowRecentOnEmpty is true

# View files
xcd README.md          # Markdown viewer (glow/mdcat/bat fallback)
xcd src/main.ts        # Syntax highlighted code
xcd image.png          # Terminal image preview (catimg)
xcd clip.mp4           # Video playback (mpv, bun-terminal-media-player fallback)
xcd document.pdf       # Raw content fallback

# Config management
xcd -ShowConfig        # Display current config
xcd -ShowScheme        # Print JSON Schema for ~/.xcd.json
xcd -EditConfig        # Open ~/.xcd.json in $EDITOR/code/notepad
xcd -Recent            # List recent directories by frecency
xcd -ClearHistory      # Clear ~/.xcd_history.json
```

## Configuration

Create `~/.xcd.json` (or run `xcd -EditConfig`). Point `"$schema"` at the shipped schema for editor validation (`xcd -ShowScheme` prints it; after install it lives next to the module as `xcd.schema.json`).

```json
{
  "$schema": "https://raw.githubusercontent.com/involvex/xcd/refs/heads/main/xcd.schema.json",
  "MarkdownViewer": "auto",
  "ImageViewer": "auto",
  "VideoViewer": "auto",
  "BunPlayerPath": "~/.bun-terminal-media-player",
  "ShowHidden": true,
  "GitStatus": true,
  "Colors": "default",
  "Icons": true,
  "ListingFormat": "default",
  "TreeDepth": 1,
  "ShowSizes": true,
  "HumanReadableSizes": true,
  "SortBy": "Name",
  "SortDescending": false,
  "ShowPermissions": false,
  "ShowOwner": false,
  "JumpEnabled": false,
  "JumpTool": "zoxide",
  "TrackHistory": true,
  "HistorySize": 1000,
  "ShowRecentOnEmpty": true,
  "RecentCount": 10
}
```

History is stored separately in `~/.xcd_history.json` (override with `XCD_HISTORY_PATH`). Paths can be sensitive; use `xcd -ClearHistory` to reset. Nothing is uploaded.

### Options

| Key | Values | Description |
| ----- | -------- | ------------- |
| `MarkdownViewer` | `auto`, `glow`, `mdcat`, `bun`, `bat`, `cat` | Markdown renderer priority |
| `ImageViewer` | `auto`, `catimg` | Image preview tool |
| `VideoViewer` | `auto`, `mpv`, `bun`, `system` | Video player (`mpv` first, `bun` = bun-terminal-media-player, `system` = OS default) |
| `BunPlayerPath` | path | Clone location of bun-terminal-media-player (default `~/.bun-terminal-media-player`) |
| `ShowHidden` | `true`, `false` | Show hidden files in listing |
| `GitStatus` | `true`, `false` | Show git porcelain status |
| `Colors` | `default`, `dark`, `light` | Color scheme for output |
| `Icons` | `true`, `false` | Show 📁/📄 icons |
| `ListingFormat` | `default`, `long`, `tree`, `columns` | Default directory listing format |
| `TreeDepth` | `1-10` | Maximum depth for tree view |
| `ShowSizes` | `true`, `false` | Show file sizes in listings |
| `HumanReadableSizes` | `true`, `false` | Human-readable sizes (1.2K vs 1234) |
| `SortBy` | `Name`, `Size`, `Time`, `Type` | Default sort field |
| `SortDescending` | `true`, `false` | Reverse sort order |
| `ShowPermissions` | `true`, `false` | Show permissions in long format |
| `ShowOwner` | `true`, `false` | Show owner in long format |
| `JumpEnabled` | `true`, `false` | Use zoxide when the target is not an existing path (default `false`) |
| `JumpTool` | `zoxide`, `fzf` | `zoxide` = non-interactive query; `fzf` = `zoxide query -i` (needs `fzf` in PATH) |
| `TrackHistory` | `true`, `false` | Record successful directory navigations (default `true`) |
| `HistorySize` | integer | Max entries in `~/.xcd_history.json` (default `1000`) |
| `ShowRecentOnEmpty` | `true`, `false` | Print a Recent block before empty `xcd` listing (default `true`) |
| `RecentCount` | integer | How many recent paths to show (default `10`) |

### Environment Variable Overrides

These environment variables override `~/.xcd.json`. The names are the ones below, for example `$env:XCD_MD_VIEWER = 'glow'`.

Listing-specific overrides:
- `XCD_LISTING_FORMAT`, `XCD_TREE_DEPTH`, `XCD_SHOW_SIZES`
- `XCD_HUMAN_READABLE`, `XCD_SORT_BY`, `XCD_SORT_DESC`
- `XCD_SHOW_PERMISSIONS`, `XCD_SHOW_OWNER`

Video overrides:
- `XCD_VIDEO_VIEWER`, `XCD_BUN_PLAYER_PATH`

Jump overrides:
- `XCD_JUMP_ENABLED`, `XCD_JUMP_TOOL`

History overrides:
- `XCD_TRACK_HISTORY`, `XCD_HISTORY_SIZE`, `XCD_SHOW_RECENT_ON_EMPTY`, `XCD_RECENT_COUNT`, `XCD_HISTORY_PATH`

## Dependencies

Optional but recommended:

| Tool | Purpose | Install |
| ------ | --------- | --------- |
| `glow` | Best markdown rendering | `scoop install glow` / `brew install glow` |
| `mdcat` | Fast markdown with images | `cargo install mdcat` |
| `bat` | Syntax highlighting | `scoop install bat` / `brew install bat` |
| `bun` | Fast markdown rendering | `scoop install bun` / `brew install bun` / `curl -fsSL https://bun.sh/install | bash` |
| `catimg` | Terminal image preview | Optional. Install it on `PSModulePath` yourself; it is not part of this module. |
| `mpv` | Video playback (primary) | `scoop install mpv` / `brew install mpv` |
| `bun-terminal-media-player` | In-terminal ASCII video (Windows-only fallback) | `git clone https://github.com/involvex/bun-terminal-media-player.git ~/.bun-terminal-media-player` then `bun install` |
| `git` | Git status in listings | Built-in |
| `zoxide` | Fuzzy directory jump when `JumpEnabled` | `winget install ajeetdsouza.zoxide` / `scoop install zoxide` |
| `fzf` | Interactive picker when `JumpTool` is `fzf` | `scoop install fzf` / `winget install junegunn.fzf` |

## Requirements

- PowerShell 7.0+
- Windows / Linux / macOS

## License

MIT. See [LICENSE](LICENSE). The module manifest sets `LicenseUri` to https://github.com/involvex/xcd/blob/main/LICENSE for PowerShell Gallery and winget metadata.
