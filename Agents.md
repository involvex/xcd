# Agents.md - xcd Development Guide

This file guides AI agents working on the xcd PowerShell module.

## Project Structure

```
xcd/
├── Xcd.psd1         # Module manifest (version, metadata)
├── Xcd.psm1         # Module implementation (single file)
├── xcd.schema.json  # JSON Schema for ~/.xcd.json
├── Readme.md        # User documentation
├── Plan.md          # Roadmap & status
├── .gitignore       # Git ignore rules
└── Agents.md        # This file
```

## Module Architecture

**Entry point**: `xcd` function (exported)

- Parameter sets: `Path` (default), `Config` (`-EditConfig`, `-ShowConfig`, `-ShowScheme`), `History` (`-Recent`, `-ClearHistory`), `Listing`
- `ValueFromRemainingArguments` allows unquoted paths with spaces

**Private helpers** (not exported):

- `Resolve-XcdPath` - Path expansion (`~`, `$env:`, relative)
- `Get-XcdConfig` / `Save-XcdConfig` - Config loading/saving
- `Show-XcdDirectory` - Enhanced `ls` with git status
- `Add-XcdHistory` / `Get-XcdRecent` / `Clear-XcdHistory` / `Set-XcdLocation` - Frecency history
- `Invoke-XcdFile` - Dispatcher by extension
- `Invoke-XcdMarkdown` / `Invoke-XcdImage` - Viewers
- `Edit-XcdConfig` / `Show-XcdConfig` / `Show-XcdScheme` - Config UI

**Config**: `~/.xcd.json` + env var overrides (`XCD_*`); schema in `xcd.schema.json`
**History**: `~/.xcd_history.json` (override with `XCD_HISTORY_PATH` or `$script:XcdHistoryPath` in tests)

**Tab completion**: Registered on import via `Register-ArgumentCompleter`

## Development Workflow

```powershell
# Test changes
Import-Module D:\repos\xcd\Xcd.psd1 -Force
xcd                    # Test listing
xcd Plan.md            # Test markdown
xcd .git               # Test directory nav
xcd -ShowConfig        # Test config
xcd -ShowScheme        # Test schema dump
xcd -Recent            # Test frecency list
xcd -ClearHistory      # Test history reset

# Check help
Get-Help xcd -Full
```

## Key Patterns

1. **Config access**: Use `$script:XcdConfig` (loaded once at module import)
2. **Error handling**: Try/catch with `Write-Error`, return non-zero exit code
3. **Viewer fallback**: Priority chain with graceful degradation
4. **Path resolution**: Always use `ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath`
5. **Icons/emoji**: Check `$script:XcdConfig.Icons` before emitting

## Adding New File Types

1. Add extension to `Invoke-XcdFile` dispatcher
2. Create `Invoke-Xcd<Type>` handler
3. Add to tab completion extensions list
4. Add config option if viewer is configurable
5. Update Readme.md

## Testing Checklist

- [ ] `xcd` (no args) - directory listing with git status
- [ ] `xcd ~` - home directory expansion
- [ ] `xcd $env:TEMP` - env var expansion
- [ ] `xcd path with spaces` - unquoted multi-arg
- [ ] `xcd file.md` - markdown viewer chain
- [ ] `xcd file.ts` - bat syntax highlight
- [ ] `xcd image.png` - catimg preview
- [ ] `xcd -ShowConfig` - config display
- [ ] `xcd -ShowScheme` - prints xcd.schema.json
- [ ] `xcd -EditConfig` - opens editor
- [ ] `xcd -Recent` / `xcd -ClearHistory` - history list and clear
- [ ] Empty `xcd` shows Recent block when history exists
- [ ] Tab completion: dirs, .md, images
- [ ] `Get-Help xcd` - full help renders
- [ ] Config persistence: edit JSON, restart, verify

## Common Issues

| Issue | Fix |
| ------- | ----- |
| Config not loading | Check JSON syntax, `ConvertFrom-Json` errors |
| Tab completion missing | Re-import module (`-Force`), check `Register-ArgumentCompleter` |
| Viewer not found | Verify `Get-Command` checks, check PATH |
| Git status missing | Ensure `.git` exists, `git status --porcelain` works |
| Icons garbled | Set `Icons: false` in config, or use terminal with emoji support |

## Versioning

Update `ModuleVersion` in `Xcd.psd1` for releases. Follow SemVer.

## Publishing

Do not publish the repository root. `Publish-Module` uses the folder name as the module name, and the root also contains tests and docs.

```powershell
./packaging/Publish-Xcd.ps1 -Repository PSGallery -NuGetApiKey $key
```

The GitHub workflow `Publish PowerShell Gallery` is `workflow_dispatch` only. Run it from the default branch. It needs the `PSGALLERY_API_KEY` secret. The manifest points `LicenseUri` at the MIT `LICENSE` on the default branch.
