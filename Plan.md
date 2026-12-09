# xcd - Smart Directory Navigation (Implementation Status)

## Current State: ✅ Working Module

**Structure:**

```
xcd/
├── Xcd.psd1         # Module manifest
├── Xcd.psm1         # Module implementation
├── xcd.schema.json  # JSON Schema for ~/.xcd.json
├── Readme.md        # User documentation
├── Agents.md        # AI agent guide
├── Plan.md          # This file
└── .gitignore       # Git ignore rules
```

**Usage:**

```powershell
Import-Module D:\repos\xcd\Xcd.psd1
xcd                    # List directory with git status
xcd ~/projects         # Navigate (supports ~, $env:VAR)
xcd ./README.md        # View markdown (glow/mdcat/bat fallback)
xcd src/main.ts        # View code file (bat syntax highlight)
xcd image.png          # View image (catimg)
xcd -ShowConfig        # Display config
xcd -ShowScheme        # Print JSON Schema for ~/.xcd.json
xcd -EditConfig        # Open ~/.xcd.json in editor
xcd -Recent            # Top directories by frecency
xcd -ClearHistory      # Clear ~/.xcd_history.json

# Enhanced listings
xcd -Format tree       # Tree view
xcd -Format long       # Detailed listing
xcd -Format columns    # Column layout
xcd -Sort Size -Descending  # Sort by size
xcd -Tree              # Shortcut for tree view
xcd -Long              # Shortcut for long format
```

**Features Implemented:**

- ✅ Path resolution: `~`, `$env:VAR`, relative paths, spaces without quotes
- ✅ Directory listing with git status (porcelain)
- ✅ **Enhanced directory listings**: multiple formats (default, long, tree, columns), sorting (Name, Size, Time, Type), human-readable sizes, color schemes
- ✅ Markdown viewer priority: config → glow → mdcat → bat → cat fallback
- ✅ Image viewer: catimg (with file info fallback)
- ✅ Code file viewing: bat/batcat syntax highlighting fallback to Get-Content
- ✅ Tab completion (directories + *.md + image files + parameters)
- ✅ Full comment-based help (`Get-Help xcd`)
- ✅ Config file: `~/.xcd.json` with env var overrides (`XCD_*`)
- ✅ Config management: `xcd -ShowConfig`, `xcd -ShowScheme`, `xcd -EditConfig`
- ✅ Config JSON Schema: `xcd.schema.json` (editor `$schema` + `xcd -ShowScheme`)
- ✅ Proper module structure with manifest
- ✅ Error handling with friendly messages
- ✅ **Fuzzy directory jump** (optional): `JumpEnabled` + `zoxide` when the target is not an existing path; `JumpTool` `fzf` for interactive `zoxide query -i`
- ✅ **Recent directories / frecency**: `~/.xcd_history.json`, `xcd -Recent` / `-ClearHistory`, optional Recent block on empty `xcd` (`TrackHistory` default on)

---

## Remaining Enhancements (Priority Order)

### Medium

- [ ] **Bookmarks / named directories** - short names for frequent paths
- [ ] **Alias `cd`** - optional `Set-Alias cd xcd` in profile
- [ ] **Tests** - expand Pester coverage for remaining path edge cases

### Low

- [ ] **Scoop/Chocolatey package** - for easy install
- [ ] **Cross-shell** - generate fish/zsh/bash completions from same logic

---

## On Bun CLI (Decision: Not Needed)

The hybrid Bun+PWSH approach adds latency and complexity. Pure PowerShell module:

- ✅ Direct shell navigation (no subprocess)
- ✅ Instant startup (no runtime spin-up)
- ✅ Native tab completion
- ✅ Full access to PS providers (HKLM:, Cert:, etc.)

Use Bun only if you need:

- Complex fuzzy finding (fzf-style UI)
- Cross-shell portability (would need wrappers per shell)
- Heavy computation better suited to JS/TS

---

## Quick Install (for user)

```powershell
# One-time: copy module to PSModulePath
$modPath = Join-Path $env:USERPROFILE 'Documents\PowerShell\Modules\Xcd'
Copy-Item D:\repos\xcd\* -Destination $modPath -Recurse -Force

# Then in profile:
Import-Module Xcd
# Optional: Set-Alias cd xcd
```
