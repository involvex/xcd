<#
.SYNOPSIS
    Smart directory navigation and file viewing (extended cd).

.DESCRIPTION
    Enhanced cd replacement that intelligently handles paths:
    - No arguments: lists current directory with git status
    - Directory: changes to it (Set-Location)
    - Markdown file: opens in preferred terminal viewer
    - Image file: displays in terminal (catimg)
    - Video file: plays with mpv (or bun-terminal-media-player / system default)
    - Other file: displays with syntax highlighting (bat) or raw content
    - Supports ~, environment variables, and relative paths

.PARAMETER Path
    Target path. Supports ~, $env:VAR, relative paths. If omitted, lists current directory.
    Accepts multiple arguments joined as a single path (ValueFromRemainingArguments).

.PARAMETER Format
    Directory listing format: default, long, tree, columns.

.PARAMETER Depth
    Tree view depth. When omitted, TreeDepth from config is used (default 1).

.PARAMETER Long
    Shortcut for -Format long (detailed listing like ls -l).

.PARAMETER Tree
    Shortcut for -Format tree (tree view).

.PARAMETER Sort
    Sort field: Name, Size, Time, Type (default: Name, config: SortBy).

.PARAMETER Descending
    Reverse sort order (config: SortDescending).

.PARAMETER Sizes
    Show file sizes (default: true, config: ShowSizes).

.PARAMETER NoSizes
    Hide file sizes.

.PARAMETER EditConfig
    Open ~/.xcd.json in editor ($EDITOR, code, notepad).

.PARAMETER ShowConfig
    Display current configuration.

.PARAMETER ShowScheme
    Print the JSON Schema for ~/.xcd.json (from xcd.schema.json next to the module).

.PARAMETER Recent
    List top recent directories by frecency score (visits / (1 + age in days)).

.PARAMETER ClearHistory
    Clear ~/.xcd_history.json (or XCD_HISTORY_PATH).

.EXAMPLE
    xcd
    Lists current directory with enhanced output.

.EXAMPLE
    xcd ~/projects
    Changes to $HOME/projects.

.EXAMPLE
    xcd ./README.md
    Opens README.md in markdown viewer (glow, mdcat, bat, or fallback).

.EXAMPLE
    xcd src/main.ts
    Displays TypeScript file with syntax highlighting (bat) or Get-Content.

.EXAMPLE
    xcd image.png
    Displays image in terminal using catimg.

.EXAMPLE
    xcd clip.mp4
    Plays video with mpv (or bun-terminal-media-player / system default).

.EXAMPLE
    xcd -Format tree
    Shows a directory tree using the configured depth.

.EXAMPLE
    xcd -Format tree -Depth 3
    Shows directory tree view with depth 3.

.EXAMPLE
    xcd -Format long
    Shows detailed listing with permissions, owner, size, time.

.EXAMPLE
    xcd -Sort Size -Descending
    Lists files sorted by size, largest first.

.EXAMPLE
    xcd -Format columns
    Shows directory in column layout.

.EXAMPLE
    xcd myproject
    With JumpEnabled and zoxide installed, jumps to the best matching directory when myproject is not an existing path.

.EXAMPLE
    xcd -ShowScheme
    Prints the JSON Schema for ~/.xcd.json (for editors and validation).

.EXAMPLE
    xcd -Recent
    Lists top directories by frecency from ~/.xcd_history.json.

.EXAMPLE
    xcd -ClearHistory
    Clears the directory history file.

.NOTES
    Requires PowerShell 7+ for best experience.
    Optional dependencies: glow, mdcat, bat, bun, catimg, git, mpv.
    Configure via ~/.xcd.json or environment variables:
    - XCD_MD_VIEWER: markdown viewer (glow, mdcat, bun, bat)
    - XCD_IMAGE_VIEWER: image viewer (catimg)
    - XCD_VIDEO_VIEWER: video player (auto, mpv, bun, system)
    - XCD_BUN_PLAYER_PATH: path to bun-terminal-media-player clone
    - XCD_SHOW_HIDDEN: show hidden files (true/false)
    - XCD_GIT_STATUS: show git status in listing (true/false)
    - XCD_COLORS: color scheme (default, dark, light)
    - XCD_ICONS: show icons (true/false)
    - XCD_LISTING_FORMAT: default format (default, long, tree, columns)
    - XCD_TREE_DEPTH: tree view depth (integer)
    - XCD_SHOW_SIZES: show file sizes (true/false)
    - XCD_HUMAN_READABLE: human-readable sizes (true/false)
    - XCD_SORT_BY: default sort field (Name, Size, Time, Type)
    - XCD_SORT_DESC: reverse sort order (true/false)
    - XCD_SHOW_PERMISSIONS: show permissions in long format (true/false)
    - XCD_SHOW_OWNER: show owner in long format (true/false)
    - XCD_JUMP_ENABLED: enable fuzzy directory jump via zoxide (true/false)
    - XCD_JUMP_TOOL: jump UI mode (zoxide, fzf) — fzf uses interactive zoxide query (-i)
    - XCD_TRACK_HISTORY: record successful directory navigations (true/false)
    - XCD_HISTORY_SIZE: max history entries (integer)
    - XCD_SHOW_RECENT_ON_EMPTY: show Recent block before empty listing (true/false)
    - XCD_RECENT_COUNT: how many recent paths to show (integer)
    - XCD_HISTORY_PATH: override path for ~/.xcd_history.json
#>

function xcd {
    [CmdletBinding(DefaultParameterSetName = 'Path')]
    param(
        [Parameter(
            Position = 0,
            ValueFromRemainingArguments = $true,
            ParameterSetName = 'Path'
        )]
        [string[]]$Path,

        [Parameter(ParameterSetName = 'Config')]
        [switch]$EditConfig,

        [Parameter(ParameterSetName = 'Config')]
        [switch]$ShowConfig,

        [Parameter(ParameterSetName = 'Config')]
        [switch]$ShowScheme,

        [Parameter(ParameterSetName = 'History')]
        [switch]$Recent,

        [Parameter(ParameterSetName = 'History')]
        [switch]$ClearHistory,

        [Parameter(ParameterSetName = 'Listing')]
        [ValidateSet('default','long','tree','columns')]
        [string]$Format,

        [Parameter(ParameterSetName = 'Listing')]
        [int]$Depth,

        [Parameter(ParameterSetName = 'Listing')]
        [switch]$Long,

        [Parameter(ParameterSetName = 'Listing')]
        [switch]$Tree,

        [Parameter(ParameterSetName = 'Listing')]
        [ValidateSet('Name','Size','Time','Type')]
        [string]$Sort,

        [Parameter(ParameterSetName = 'Listing')]
        [switch]$Descending,

        [Parameter(ParameterSetName = 'Listing')]
        [switch]$Sizes,

        [Parameter(ParameterSetName = 'Listing')]
        [switch]$NoSizes
    )

    # Load config
    $script:XcdConfig = Get-XcdConfig

    # --- Config management ---
    if ($EditConfig) {
        return Edit-XcdConfig
    }
    if ($ShowConfig) {
        return Show-XcdConfig
    }
    if ($ShowScheme) {
        return Show-XcdScheme
    }

    # --- History ---
    if ($Recent) {
        return Show-XcdRecent
    }
    if ($ClearHistory) {
        return Clear-XcdHistory
    }

    # --- Resolve target path ---
    $target = Resolve-XcdPath -Path $Path
    if (-not $target) {
        # Pass only flags the caller set. Otherwise Show-XcdDirectory keeps ~/.xcd.json and XCD_* values.
        $listing = @{}
        if ($Tree) { $listing.Format = 'tree' }
        elseif ($Long) { $listing.Format = 'long' }
        elseif ($PSBoundParameters.ContainsKey('Format')) { $listing.Format = $Format }
        if ($PSBoundParameters.ContainsKey('Depth')) { $listing.Depth = $Depth }
        if ($PSBoundParameters.ContainsKey('Sort')) { $listing.SortBy = $Sort }
        if ($PSBoundParameters.ContainsKey('Descending')) { $listing.SortDescending = [bool]$Descending }
        if ($NoSizes) { $listing.ShowSizes = $false }
        elseif ($Sizes) { $listing.ShowSizes = $true }

        return Show-XcdDirectory @listing
    }

    # --- Handle based on type ---
    if (Test-Path -Path $target -PathType Leaf) {
        return Invoke-XcdFile -Path $target
    }
    if (Test-Path -Path $target -PathType Container) {
        return Set-XcdLocation -Path $target
    }

    if ($script:XcdConfig.JumpEnabled) {
        $query = ($Path -join ' ').Trim()
        return Invoke-XcdZoxideJump -Query $query
    }

    # Fallback: let PowerShell handle it (aliases, drives, etc.)
    try {
        Set-XcdLocation -Path $target
    }
    catch {
        Write-Error "xcd: Cannot navigate to '$target': $($_.Exception.Message)"
        return 1
    }
}

# ============================================================================
# Config Management
# ============================================================================

function ConvertTo-XcdBoolValue {
    param($Value, [bool]$Default)
    if ($null -eq $Value) { return $Default }
    if ($Value -is [bool]) { return [bool]$Value }
    switch -Regex ([string]$Value) {
        '^(?i:1|true|yes)$' { return $true }
        '^(?i:0|false|no)$' { return $false }
        default { return $Default }
    }
}

function ConvertTo-XcdIntValue {
    param($Value, [int]$Default, [int]$Minimum)
    if ($null -eq $Value) { return $Default }
    $parsed = 0
    $parsedOk = $false
    if ($Value -is [int] -or $Value -is [long] -or $Value -is [double]) {
        try {
            $parsed = [int]$Value
            $parsedOk = $true
        }
        catch {
            $parsedOk = $false
        }
    }
    elseif ([int]::TryParse([string]$Value, [ref]$parsed)) {
        $parsedOk = $true
    }
    if (-not $parsedOk -or $parsed -lt $Minimum) { return $Default }
    return $parsed
}

function Resolve-XcdConfig {
    param($Merged, $Defaults)
    $boolKeys = @(
        'ShowHidden', 'GitStatus', 'Icons', 'ShowSizes', 'HumanReadableSizes',
        'SortDescending', 'ShowPermissions', 'ShowOwner', 'JumpEnabled',
        'TrackHistory', 'ShowRecentOnEmpty'
    )
    foreach ($key in $boolKeys) {
        $Merged[$key] = ConvertTo-XcdBoolValue $Merged[$key] ([bool]$Defaults[$key])
    }
    $Merged.TreeDepth = ConvertTo-XcdIntValue $Merged.TreeDepth ([int]$Defaults.TreeDepth) 0
    $Merged.HistorySize = ConvertTo-XcdIntValue $Merged.HistorySize ([int]$Defaults.HistorySize) 1
    $Merged.RecentCount = ConvertTo-XcdIntValue $Merged.RecentCount ([int]$Defaults.RecentCount) 1
    if ($Merged.ListingFormat -notin @('default', 'long', 'tree', 'columns')) {
        $Merged.ListingFormat = $Defaults.ListingFormat
    }
    if ($Merged.SortBy -notin @('Name', 'Size', 'Time', 'Type')) {
        $Merged.SortBy = $Defaults.SortBy
    }
    if ($Merged.Colors -notin @('default', 'dark', 'light')) {
        $Merged.Colors = $Defaults.Colors
    }
    if ($Merged.JumpTool -notin @('zoxide', 'fzf')) {
        $Merged.JumpTool = $Defaults.JumpTool
    }
    return $Merged
}

function Get-XcdConfig {
    $configPath = Join-Path $HOME '.xcd.json'
    $defaultConfig = @{
        MarkdownViewer       = 'auto'   # auto, glow, mdcat, bun, bat, cat
        ImageViewer          = 'auto'   # auto, catimg
        VideoViewer          = 'auto'   # auto, mpv, bun, system
        BunPlayerPath        = (Join-Path $HOME '.bun-terminal-media-player')
        ShowHidden           = $true
        GitStatus            = $true
        Colors               = 'default' # default, dark, light
        Icons                = $true
        ListingFormat        = 'default' # default, long, tree, columns
        TreeDepth            = 1
        ShowSizes            = $true
        HumanReadableSizes   = $true
        SortBy               = 'Name'    # Name, Size, Time, Type
        SortDescending       = $false
        ShowPermissions      = $false
        ShowOwner            = $false
        JumpEnabled          = $false   # opt-in: requires external zoxide
        JumpTool             = 'zoxide' # zoxide = query; fzf = zoxide query -i (interactive)
        TrackHistory         = $true    # record successful directory navigations
        HistorySize          = 1000     # max entries in ~/.xcd_history.json
        ShowRecentOnEmpty    = $true    # print Recent block before empty listing
        RecentCount          = 10       # how many recent paths to show
    }

    $merged = @{}
    if (Test-Path $configPath) {
        try {
            $json = Get-Content $configPath -Raw | ConvertFrom-Json
            foreach ($key in $defaultConfig.Keys) {
                $merged[$key] = if ($json.PSObject.Properties[$key]) { $json.$key } else { $defaultConfig[$key] }
            }
        }
        catch {
            Write-Warning "xcd: Failed to parse $configPath, using defaults"
            foreach ($key in $defaultConfig.Keys) { $merged[$key] = $defaultConfig[$key] }
        }
    }
    else {
        foreach ($key in $defaultConfig.Keys) { $merged[$key] = $defaultConfig[$key] }
    }

    # Environment variables take precedence over file config.
    # Typed values are checked in Resolve-XcdConfig so a bad value falls back
    # instead of throwing on the next listing.
    if ($env:XCD_MD_VIEWER)          { $merged.MarkdownViewer = $env:XCD_MD_VIEWER }
    if ($env:XCD_IMAGE_VIEWER)       { $merged.ImageViewer = $env:XCD_IMAGE_VIEWER }
    if ($env:XCD_VIDEO_VIEWER)       { $merged.VideoViewer = $env:XCD_VIDEO_VIEWER }
    if ($env:XCD_BUN_PLAYER_PATH)    { $merged.BunPlayerPath = $env:XCD_BUN_PLAYER_PATH }
    if ($env:XCD_SHOW_HIDDEN)        { $merged.ShowHidden = $env:XCD_SHOW_HIDDEN }
    if ($env:XCD_GIT_STATUS)         { $merged.GitStatus = $env:XCD_GIT_STATUS }
    if ($env:XCD_COLORS)             { $merged.Colors = $env:XCD_COLORS }
    if ($env:XCD_ICONS)              { $merged.Icons = $env:XCD_ICONS }
    if ($env:XCD_LISTING_FORMAT)     { $merged.ListingFormat = $env:XCD_LISTING_FORMAT }
    if ($env:XCD_TREE_DEPTH)         { $merged.TreeDepth = $env:XCD_TREE_DEPTH }
    if ($env:XCD_SHOW_SIZES)         { $merged.ShowSizes = $env:XCD_SHOW_SIZES }
    if ($env:XCD_HUMAN_READABLE)     { $merged.HumanReadableSizes = $env:XCD_HUMAN_READABLE }
    if ($env:XCD_SORT_BY)            { $merged.SortBy = $env:XCD_SORT_BY }
    if ($env:XCD_SORT_DESC)          { $merged.SortDescending = $env:XCD_SORT_DESC }
    if ($env:XCD_SHOW_PERMISSIONS)   { $merged.ShowPermissions = $env:XCD_SHOW_PERMISSIONS }
    if ($env:XCD_SHOW_OWNER)         { $merged.ShowOwner = $env:XCD_SHOW_OWNER }
    if ($env:XCD_JUMP_ENABLED)       { $merged.JumpEnabled = $env:XCD_JUMP_ENABLED }
    if ($env:XCD_JUMP_TOOL)          { $merged.JumpTool = $env:XCD_JUMP_TOOL }
    if ($env:XCD_TRACK_HISTORY)      { $merged.TrackHistory = $env:XCD_TRACK_HISTORY }
    if ($env:XCD_HISTORY_SIZE)       { $merged.HistorySize = $env:XCD_HISTORY_SIZE }
    if ($env:XCD_SHOW_RECENT_ON_EMPTY) { $merged.ShowRecentOnEmpty = $env:XCD_SHOW_RECENT_ON_EMPTY }
    if ($env:XCD_RECENT_COUNT)       { $merged.RecentCount = $env:XCD_RECENT_COUNT }

    return (Resolve-XcdConfig -Merged $merged -Defaults $defaultConfig)
}

# ============================================================================
# Helper Functions for Enhanced Directory Listing
# ============================================================================

function Get-XcdColorScheme {
    param([string]$Scheme = 'default')

    $schemes = @{
        default = @{
            Dir          = 'Cyan'
            File         = 'White'
            Size         = 'Gray'
            Time         = 'Gray'
            Permissions  = 'DarkGray'
            Owner        = 'DarkGray'
            GitClean     = 'Green'
            GitModified  = 'Yellow'
            GitUntracked = 'Red'
            GitStaged    = 'Cyan'
            TreeBranch   = 'DarkGray'
            TreeConnector= 'DarkGray'
        }
        dark = @{
            Dir          = 'BrightCyan'
            File         = 'White'
            Size         = 'Gray'
            Time         = 'Gray'
            Permissions  = 'DarkGray'
            Owner        = 'DarkGray'
            GitClean     = 'BrightGreen'
            GitModified  = 'BrightYellow'
            GitUntracked = 'BrightRed'
            GitStaged    = 'BrightCyan'
            TreeBranch   = 'Gray'
            TreeConnector= 'Gray'
        }
        light = @{
            Dir          = 'DarkBlue'
            File         = 'Black'
            Size         = 'DarkGray'
            Time         = 'DarkGray'
            Permissions  = 'Gray'
            Owner        = 'Gray'
            GitClean     = 'DarkGreen'
            GitModified  = 'DarkGoldenrod'
            GitUntracked = 'DarkRed'
            GitStaged    = 'DarkCyan'
            TreeBranch   = 'Gray'
            TreeConnector= 'Gray'
        }
    }
    return $schemes[$Scheme] ?? $schemes.default
}

function Format-XcdSize {
    param([long]$Bytes, [bool]$HumanReadable = $true)
    if (-not $HumanReadable -or $Bytes -lt 1024) { return "$Bytes B" }
    $units = 'B','KB','MB','GB','TB'
    $i = [math]::Floor([math]::Log($Bytes, 1024))
    $size = [math]::Round($Bytes / [math]::Pow(1024, $i), 1)
    return "$size $($units[$i])"
}

function Get-XcdGitStatusColor {
    param([string]$Status, [hashtable]$Colors)
    switch -Regex ($Status) {
        '^\?\?'   { return $Colors.GitUntracked }
        '^M'      { return $Colors.GitModified }
        '^A'      { return $Colors.GitStaged }
        '^D'      { return $Colors.GitModified }
        '^R'      { return $Colors.GitModified }
        '^\sM'    { return $Colors.GitModified }
        '^\sD'    { return $Colors.GitModified }
        '^!!'     { return $Colors.GitUntracked }
        default   { return $Colors.GitClean }
    }
}

function Get-XcdSortedItem {
    param([System.IO.FileSystemInfo[]]$Items, [string]$SortBy, [bool]$Descending)
    if (-not $Items) { return @() }
    $scriptBlock = switch ($SortBy) {
        'Size'  { { $_.Length } }
        'Time'  { { $_.LastWriteTime } }
        'Type'  { { if ($_.PSIsContainer) { 0 } else { 1 } }, { $_.Name } }
        default { { $_.Name } }
    }
    $sorted = @($Items | Sort-Object $scriptBlock)
    if ($Descending) { return $sorted[($sorted.Count - 1)..0] }
    return $sorted
}

function Save-XcdConfig {
    param([hashtable]$Config)
    $configPath = Join-Path $HOME '.xcd.json'
    try {
        $Config | ConvertTo-Json -Depth 3 | Set-Content $configPath -Encoding utf8
        Write-Host "Config saved to $configPath"
    }
    catch {
        Write-Error "xcd: Failed to save config: $($_.Exception.Message)"
        return 1
    }
}

function Edit-XcdConfig {
    $configPath = Join-Path $HOME '.xcd.json'
    if (-not (Test-Path $configPath)) {
        $defaultConfig = Get-XcdConfig
        Save-XcdConfig $defaultConfig
    }
    $editor = if ($env:EDITOR) { $env:EDITOR } elseif ($env:VISUAL) { $env:VISUAL } elseif (Get-Command code -ErrorAction SilentlyContinue) { 'code' } elseif (Get-Command notepad -ErrorAction SilentlyContinue) { 'notepad' } else { $null }
    if (-not $editor) {
        Write-Error "xcd: No editor found. Set EDITOR or VISUAL, then run xcd -EditConfig. Config file: $configPath"
        return 1
    }
    & $editor $configPath
}

function Show-XcdConfig {
    $configPath = Join-Path $HOME '.xcd.json'
    $config = $script:XcdConfig
    Write-Host "xcd configuration:" -ForegroundColor Cyan
    Write-Host "  Config file: $configPath"
    Write-Host "  Exists: $(Test-Path $configPath)"
    Write-Host ""
    $config.GetEnumerator() | ForEach-Object {
        Write-Host "  $($_.Key): $($_.Value)"
    }
}

function Get-XcdSchemePath {
    $candidates = @(
        (Join-Path $PSScriptRoot 'xcd.schema.json')
        (Join-Path (Split-Path -Parent $PSScriptRoot) 'xcd.schema.json')
    )
    foreach ($path in $candidates) {
        if (Test-Path -LiteralPath $path) { return $path }
    }
    return $null
}

function Show-XcdScheme {
    $schemePath = Get-XcdSchemePath
    if (-not $schemePath) {
        Write-Error "xcd: Schema file not found. Expected xcd.schema.json next to the module ($PSScriptRoot)."
        return 1
    }
    Write-Host "xcd config schema:" -ForegroundColor Cyan
    Write-Host "  $schemePath"
    Write-Host ""
    Get-Content -LiteralPath $schemePath -Raw
}

# ============================================================================
# Directory history (frecency)
# ============================================================================

function Get-XcdHistoryPath {
    if ($script:XcdHistoryPath) { return [string]$script:XcdHistoryPath }
    if ($env:XCD_HISTORY_PATH) { return $env:XCD_HISTORY_PATH }
    return (Join-Path $HOME '.xcd_history.json')
}

function ConvertFrom-XcdHistoryEntry {
    param($Entry)
    $visits = 1
    $last = (Get-Date).ToUniversalTime()
    if ($null -eq $Entry) {
        return @{ Visits = $visits; LastVisited = $last }
    }
    if ($null -ne $Entry.Visits) {
        try { $visits = [int]$Entry.Visits } catch { $visits = 1 }
    }
    if ($visits -lt 1) { $visits = 1 }
    if ($Entry.LastVisited) {
        try {
            if ($Entry.LastVisited -is [datetime]) {
                $last = ([datetime]$Entry.LastVisited).ToUniversalTime()
            }
            else {
                $last = [DateTimeOffset]::Parse(
                    [string]$Entry.LastVisited,
                    [System.Globalization.CultureInfo]::InvariantCulture,
                    [System.Globalization.DateTimeStyles]::RoundtripKind
                ).UtcDateTime
            }
        }
        catch {
            $last = (Get-Date).ToUniversalTime()
        }
    }
    return @{ Visits = $visits; LastVisited = $last }
}

function ConvertTo-XcdHistoryMap {
    param($Raw)
    $map = @{}
    if ($null -eq $Raw) { return $map }

    if ($Raw -is [System.Collections.IDictionary]) {
        foreach ($key in $Raw.Keys) {
            $map[[string]$key] = ConvertFrom-XcdHistoryEntry -Entry $Raw[$key]
        }
        return $map
    }

    # ConvertFrom-Json object form: { "C:\path": { Visits, LastVisited }, ... }
    if ($Raw -is [pscustomobject]) {
        $props = @($Raw.PSObject.Properties)
        $looksLikeArrayItem = ($props.Name -contains 'Path') -and ($props.Count -le 4)
        if (-not $looksLikeArrayItem) {
            foreach ($prop in $props) {
                if ([string]::IsNullOrWhiteSpace($prop.Name)) { continue }
                $map[[string]$prop.Name] = ConvertFrom-XcdHistoryEntry -Entry $prop.Value
            }
            return $map
        }
    }

    if ($Raw -is [System.Collections.IEnumerable] -and -not ($Raw -is [string])) {
        foreach ($item in $Raw) {
            if (-not $item) { continue }
            $path = $null
            if ($item.PSObject.Properties['Path']) { $path = [string]$item.Path }
            elseif ($item -is [hashtable] -and $item.ContainsKey('Path')) { $path = [string]$item.Path }
            if ([string]::IsNullOrWhiteSpace($path)) { continue }
            $map[$path] = ConvertFrom-XcdHistoryEntry -Entry $item
        }
    }
    return $map
}

function Read-XcdHistory {
    $path = Get-XcdHistoryPath
    if (-not (Test-Path -LiteralPath $path)) {
        return @{}
    }
    try {
        $rawText = Get-Content -LiteralPath $path -Raw -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($rawText)) { return @{} }
        $json = $rawText | ConvertFrom-Json -ErrorAction Stop
        return (ConvertTo-XcdHistoryMap -Raw $json)
    }
    catch {
        Write-Warning "xcd: Failed to parse history at $path; starting empty. $($_.Exception.Message)"
        return @{}
    }
}

function Save-XcdHistory {
    param([hashtable]$Map)
    $path = Get-XcdHistoryPath
    try {
        $payload = [ordered]@{}
        foreach ($key in ($Map.Keys | Sort-Object)) {
            $entry = $Map[$key]
            $payload[$key] = @{
                Visits      = [int]$entry.Visits
                LastVisited = ([datetime]$entry.LastVisited).ToUniversalTime().ToString('o')
            }
        }
        $dir = Split-Path -Parent $path
        if ($dir -and -not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        ($payload | ConvertTo-Json -Depth 4) | Set-Content -LiteralPath $path -Encoding utf8
    }
    catch {
        Write-Verbose "xcd: Failed to save history: $($_.Exception.Message)"
    }
}

function Get-XcdHistoryScore {
    param(
        [int]$Visits,
        [datetime]$LastVisited
    )
    $now = (Get-Date).ToUniversalTime()
    $last = $LastVisited.ToUniversalTime()
    $ageDays = [math]::Max(0.0, ($now - $last).TotalDays)
    return [double]$Visits / (1.0 + $ageDays)
}

function Get-XcdRecent {
    param(
        [int]$Count = 10,
        [hashtable]$Map
    )
    if (-not $Map) { $Map = Read-XcdHistory }
    if (-not $Map -or $Map.Count -eq 0) { return @() }

    $scored = foreach ($key in $Map.Keys) {
        $entry = $Map[$key]
        $score = Get-XcdHistoryScore -Visits ([int]$entry.Visits) -LastVisited ([datetime]$entry.LastVisited)
        [pscustomobject]@{
            Path        = [string]$key
            Visits      = [int]$entry.Visits
            LastVisited = ([datetime]$entry.LastVisited).ToUniversalTime()
            Score       = $score
        }
    }
    return @($scored | Sort-Object Score -Descending | Select-Object -First $Count)
}

function Limit-XcdHistoryMap {
    param(
        [hashtable]$Map,
        [int]$MaxSize
    )
    if (-not $Map -or $Map.Count -le $MaxSize) { return $Map }
    $keep = Get-XcdRecent -Count $MaxSize -Map $Map
    $pruned = @{}
    foreach ($item in $keep) {
        $pruned[$item.Path] = @{
            Visits      = $item.Visits
            LastVisited = $item.LastVisited
        }
    }
    return $pruned
}

function Add-XcdHistory {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    if (-not $script:XcdConfig) { $script:XcdConfig = Get-XcdConfig }
    if (-not $script:XcdConfig.TrackHistory) { return }

    try {
        $normalized = [System.IO.Path]::GetFullPath($Path)
    }
    catch {
        $normalized = $Path
    }

    $map = Read-XcdHistory
    $now = (Get-Date).ToUniversalTime()
    $existingKey = $null
    foreach ($key in $map.Keys) {
        if ([string]::Equals($key, $normalized, [System.StringComparison]::OrdinalIgnoreCase)) {
            $existingKey = $key
            break
        }
    }

    if ($existingKey) {
        $entry = $map[$existingKey]
        $map[$existingKey] = @{
            Visits      = ([int]$entry.Visits) + 1
            LastVisited = $now
        }
        if ($existingKey -ne $normalized) {
            $map[$normalized] = $map[$existingKey]
            $map.Remove($existingKey)
        }
    }
    else {
        $map[$normalized] = @{
            Visits      = 1
            LastVisited = $now
        }
    }

    $maxSize = [int]$script:XcdConfig.HistorySize
    if ($maxSize -lt 1) { $maxSize = 1000 }
    $map = Limit-XcdHistoryMap -Map $map -MaxSize $maxSize
    Save-XcdHistory -Map $map
}

function Clear-XcdHistory {
    $path = Get-XcdHistoryPath
    try {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path -Force -ErrorAction Stop
        }
        Write-Host "xcd: Cleared history ($path)" -ForegroundColor Cyan
    }
    catch {
        Write-Error "xcd: Failed to clear history: $($_.Exception.Message)"
        return 1
    }
}

function Show-XcdRecent {
    param([int]$Count)
    if (-not $script:XcdConfig) { $script:XcdConfig = Get-XcdConfig }
    if (-not $PSBoundParameters.ContainsKey('Count')) {
        $Count = [int]$script:XcdConfig.RecentCount
    }
    if ($Count -lt 1) { $Count = 10 }

    $items = @(Get-XcdRecent -Count $Count)
    if ($items.Count -eq 0) {
        Write-Host 'xcd: No recent directories yet.' -ForegroundColor Yellow
        return
    }

    Write-Host "xcd recent directories (top $Count by frecency):" -ForegroundColor Cyan
    foreach ($item in $items) {
        $scoreText = ('{0:0.00}' -f $item.Score).PadLeft(8)
        $visitsText = ('{0}' -f $item.Visits).PadLeft(5)
        $lastText = $item.LastVisited.ToLocalTime().ToString('yyyy-MM-dd HH:mm')
        Write-Host ("  {0}  {1}  {2}  {3}" -f $scoreText, $visitsText, $lastText, $item.Path)
    }
}

function Show-XcdRecentBlock {
    if (-not $script:XcdConfig) { $script:XcdConfig = Get-XcdConfig }
    if (-not $script:XcdConfig.ShowRecentOnEmpty) { return }

    $count = [int]$script:XcdConfig.RecentCount
    if ($count -lt 1) { $count = 10 }
    $items = @(Get-XcdRecent -Count $count)
    if ($items.Count -eq 0) { return }

    Write-Host 'Recent:' -ForegroundColor Cyan
    foreach ($item in $items) {
        $visitsText = ('{0}' -f $item.Visits).PadLeft(4)
        Write-Host ("  {0}  {1}" -f $visitsText, $item.Path)
    }
    Write-Host ''
}

function Set-XcdLocation {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
    param([string]$Path)

    if ($PSCmdlet.ShouldProcess($Path, 'Set location')) {
        Set-Location -LiteralPath $Path -ErrorAction Stop
        if ($script:XcdConfig -and $script:XcdConfig.TrackHistory) {
            $resolved = (Get-Location).ProviderPath
            Add-XcdHistory -Path $resolved
        }
    }
}

# ============================================================================
# Helper Functions (private, not exported)
# ============================================================================

function Resolve-XcdPath {
    param([string[]]$Path)

    if (-not $Path -or ($Path.Count -eq 1 -and [string]::IsNullOrWhiteSpace($Path[0]))) {
        return $null
    }

    # Join remaining arguments as a single path (handles spaces without quotes)
    $raw = ($Path -join ' ').Trim()

    # Expand ~ to $HOME
    if ($raw -like '~*') {
        $raw = $raw -replace '^~', $HOME
    }

    # Expand environment variables ($env:VAR or ${env:VAR})
    $raw = $ExecutionContext.InvokeCommand.ExpandString($raw)

    # Resolve relative to current location
    $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($raw)

    return $resolved
}

function Resolve-XcdZoxideDestination {
    param(
        [string]$Query,
        [bool]$Interactive
    )

    $zoxideArgs = @('query')
    if ($Interactive) { $zoxideArgs += '-i' }
    $zoxideArgs += '--'
    $zoxideArgs += @($Query -split '\s+', [System.StringSplitOptions]::RemoveEmptyEntries)

    $output = & zoxide @zoxideArgs 2>&1
    if ($LASTEXITCODE -ne 0) {
        return $null
    }
    $line = if ($output -is [System.Array]) { ($output | Select-Object -Last 1) } else { [string]$output }
    $line = $line.Trim()
    if ([string]::IsNullOrWhiteSpace($line)) { return $null }
    return $line
}

function Invoke-XcdZoxideJump {
    param([string]$Query)

    if ([string]::IsNullOrWhiteSpace($Query)) {
        Write-Warning 'xcd: Jump requires a search query.'
        return 1
    }

    if (-not (Get-Command zoxide -ErrorAction SilentlyContinue)) {
        Write-Host 'xcd: zoxide is not installed. Fuzzy jump requires zoxide.' -ForegroundColor Yellow
        Write-Host '  Install: winget install ajeetdsouza.zoxide' -ForegroundColor Gray
        Write-Host '           scoop install zoxide' -ForegroundColor Gray
        return 1
    }

    $interactive = $script:XcdConfig.JumpTool -eq 'fzf'
    if ($interactive -and -not (Get-Command fzf -ErrorAction SilentlyContinue)) {
        Write-Host 'xcd: JumpTool is set to fzf but fzf was not found in PATH.' -ForegroundColor Yellow
        Write-Host '  Install: scoop install fzf   (or winget install junegunn.fzf)' -ForegroundColor Gray
        return 1
    }

    try {
        $dest = Resolve-XcdZoxideDestination -Query $Query -Interactive $interactive
    }
    catch {
        Write-Verbose "xcd: zoxide query failed: $($_.Exception.Message)"
        $dest = $null
    }

    if (-not $dest) {
        Write-Host "xcd: No zoxide match for '$Query'." -ForegroundColor Yellow
        return 1
    }

    if (-not (Test-Path -LiteralPath $dest)) {
        Write-Host "xcd: zoxide returned a path that does not exist: $dest" -ForegroundColor Yellow
        return 1
    }

    Set-XcdLocation -Path $dest
}

# ============================================================================
# Directory Listing Format Renderers
# ============================================================================

function Format-XcdDefaultView {
    param(
        [System.IO.FileSystemInfo[]]$Items,
        [hashtable]$GitStatus,
        [hashtable]$Colors,
        [hashtable]$Config
    )

    $useIcons = $Config.Icons
    $showSizes = $Config.ShowSizes
    $humanReadable = $Config.HumanReadableSizes

    foreach ($item in $Items) {
        $mode = $item.Mode.ToString()
        $name = $item.Name
        $gitCode = if ($GitStatus.ContainsKey($name)) { $GitStatus[$name] } else { '' }
        $git = if ($gitCode) { " [$gitCode]" } else { '' }

        if ($item.PSIsContainer) {
            $type = if ($useIcons) { "📁" } else { "[DIR]" }
            $typeColor = $Colors.Dir
            $sizeStr = ''
            $timeStr = ''
        } else {
            $type = if ($useIcons) { "📄" } else { "[FILE]" }
            $typeColor = $Colors.File
            $sizeStr = if ($showSizes) { " $(Format-XcdSize $item.Length $humanReadable)" } else { '' }
            $timeStr = " $($item.LastWriteTime.ToString('yyyy-MM-dd HH:mm'))"
        }

        $gitColor = if ($gitCode) { Get-XcdGitStatusColor $gitCode $Colors } else { $Colors.GitClean }

        # Build output with colors
        Write-Host -NoNewline "$type " -ForegroundColor $typeColor
        Write-Host -NoNewline "$mode" -ForegroundColor $Colors.Permissions
        if ($showSizes -and -not $item.PSIsContainer) {
            Write-Host -NoNewline "$sizeStr" -ForegroundColor $Colors.Size
        }
        Write-Host -NoNewline "$timeStr " -ForegroundColor $Colors.Time
        Write-Host -NoNewline "$name"
        if ($gitCode) {
            Write-Host -NoNewline "$git" -ForegroundColor $gitColor
        }
        Write-Host ""
    }
}

function Format-XcdLongView {
    param(
        [System.IO.FileSystemInfo[]]$Items,
        [hashtable]$GitStatus,
        [hashtable]$Colors,
        [hashtable]$Config
    )

    $showSizes = $Config.ShowSizes
    $humanReadable = $Config.HumanReadableSizes
    $showPerms = $Config.ShowPermissions
    $showOwner = $Config.ShowOwner

    foreach ($item in $Items) {
        $name = $item.Name
        $gitCode = if ($GitStatus.ContainsKey($name)) { $GitStatus[$name] } else { '' }
        $git = if ($gitCode) { " [$gitCode]" } else { '' }

        $perms = $item.Mode.ToString()
        $owner = ''
        if ($showOwner) {
            try { $owner = $item.GetAccessControl().Owner } catch { $owner = 'unknown' }
        }
        $sizeStr = if ($showSizes -and -not $item.PSIsContainer) { Format-XcdSize $item.Length $humanReadable } else { '' }
        $timeStr = $item.LastWriteTime.ToString('yyyy-MM-dd HH:mm')

        $gitColor = if ($gitCode) { Get-XcdGitStatusColor $gitCode $Colors } else { $Colors.GitClean }
        $typeColor = if ($item.PSIsContainer) { $Colors.Dir } else { $Colors.File }

        # Permissions
        if ($showPerms) { Write-Host -NoNewline "$perms " -ForegroundColor $Colors.Permissions }
        # Owner
        if ($showOwner) { Write-Host -NoNewline "$owner " -ForegroundColor $Colors.Owner }
        # Size
        if ($showSizes) { Write-Host -NoNewline "$sizeStr " -ForegroundColor $Colors.Size }
        # Time
        Write-Host -NoNewline "$timeStr " -ForegroundColor $Colors.Time
        # Name
        Write-Host -NoNewline "$name" -ForegroundColor $typeColor
        # Git
        if ($gitCode) { Write-Host -NoNewline "$git" -ForegroundColor $gitColor }
        Write-Host ""
    }
}

function Format-XcdTreeView {
    param(
        [System.IO.DirectoryInfo]$RootDir,
        [hashtable]$GitStatus,
        [hashtable]$Colors,
        [hashtable]$Config,
        [int]$CurrentDepth = 0,
        [string]$Prefix = '',
        [string]$RelativeDir = ''
    )

    if ($CurrentDepth -ge $Config.TreeDepth) { return }

    $showHidden = $Config.ShowHidden
    $useIcons = $Config.Icons
    $showSizes = $Config.ShowSizes
    $humanReadable = $Config.HumanReadableSizes

    try {
        $items = Get-ChildItem -Path $RootDir.FullName -Force:$showHidden -ErrorAction Stop |
            Sort-Object { $_.PSIsContainer }, Name
    }
    catch {
        return
    }

    $count = $items.Count
    for ($i = 0; $i -lt $count; $i++) {
        $item = $items[$i]

        # Skip .git directory to avoid deep recursion
        if ($item.Name -eq '.git' -and $item.PSIsContainer) { continue }

        $isLastItem = ($i -eq $count - 1)

        if ($isLastItem) { $connector = '└── ' } else { $connector = '├── ' }
        if ($isLastItem) { $nextPrefix = $Prefix + '    ' } else { $nextPrefix = $Prefix + '│   ' }

        $name = $item.Name
        $relativePath = if ($RelativeDir) { "$RelativeDir/$name" } else { $name }
        $gitCode = if ($GitStatus.ContainsKey($relativePath)) { $GitStatus[$relativePath] } else { '' }
        $git = if ($gitCode) { " [$gitCode]" } else { '' }

        if ($item.PSIsContainer) {
            if ($useIcons) { $type = "📁" } else { $type = "[DIR]" }
            $typeColor = $Colors.Dir
            $sizeStr = ''
        } else {
            if ($useIcons) { $type = "📄" } else { $type = "[FILE]" }
            $typeColor = $Colors.File
            if ($showSizes) { $sizeStr = " $(Format-XcdSize $item.Length $humanReadable)" } else { $sizeStr = '' }
        }

        $gitColor = if ($gitCode) { Get-XcdGitStatusColor $gitCode $Colors } else { $Colors.GitClean }

        Write-Host -NoNewline "$Prefix$connector" -ForegroundColor $Colors.TreeConnector
        Write-Host -NoNewline "$type " -ForegroundColor $typeColor
        Write-Host -NoNewline "$name"
        if ($showSizes -and -not $item.PSIsContainer) {
            Write-Host -NoNewline "$sizeStr" -ForegroundColor $Colors.Size
        }
        if ($gitCode) {
            Write-Host -NoNewline "$git" -ForegroundColor $gitColor
        }
        Write-Host ""

        if ($item.PSIsContainer) {
            Format-XcdTreeView -RootDir $item -GitStatus $GitStatus -Colors $Colors -Config $Config `
                -CurrentDepth ($CurrentDepth + 1) -Prefix $nextPrefix -RelativeDir $relativePath
        }
    }
}

function Format-XcdColumnsView {
    param(
        [System.IO.FileSystemInfo[]]$Items,
        [hashtable]$GitStatus,
        [hashtable]$Config
    )

    $useIcons = $Config.Icons
    $showSizes = $Config.ShowSizes
    $humanReadable = $Config.HumanReadableSizes

    # Get console width
    try { $width = $Host.UI.RawUI.WindowSize.Width } catch { $width = 120 }
    if ($width -lt 40) { $width = 120 }

    # Calculate max name length + icon + git status
    $maxNameLen = 0
    foreach ($item in $Items) {
        $name = $item.Name
        $gitCode = if ($GitStatus.ContainsKey($name)) { $GitStatus[$name] } else { '' }
        $gitLen = if ($gitCode) { $gitCode.Length + 2 } else { 0 } # brackets
        $iconLen = if ($useIcons) { 2 } else { 5 } # emoji or [DIR]/[FILE]
        $sizeLen = if ($showSizes -and -not $item.PSIsContainer) { (Format-XcdSize $item.Length $humanReadable).Length + 1 } else { 0 }
        $total = $name.Length + $iconLen + $gitLen + $sizeLen + 2
        if ($total -gt $maxNameLen) { $maxNameLen = $total }
    }

    $colWidth = $maxNameLen + 2
    $cols = [math]::Max(1, [math]::Floor($width / $colWidth))
    $rows = [math]::Ceiling($Items.Count / $cols)

    for ($r = 0; $r -lt $rows; $r++) {
        $line = ''
        for ($c = 0; $c -lt $cols; $c++) {
            $idx = $c * $rows + $r
            if ($idx -ge $Items.Count) { break }
            $item = $Items[$idx]
            $name = $item.Name
            $gitCode = if ($GitStatus.ContainsKey($name)) { $GitStatus[$name] } else { '' }
            $git = if ($gitCode) { " [$gitCode]" } else { '' }

            if ($item.PSIsContainer) {
                $type = if ($useIcons) { "📁" } else { "[DIR]" }
                $sizeStr = ''
            } else {
                $type = if ($useIcons) { "📄" } else { "[FILE]" }
                $sizeStr = if ($showSizes) { " $(Format-XcdSize $item.Length $humanReadable)" } else { '' }
            }

            $entry = "$type $name$sizeStr$git"
            $line += $entry.PadRight($colWidth)
        }
        Write-Host $line
    }
}

# ============================================================================
# Directory Listing
# ============================================================================

function Show-XcdDirectory {
    param(
        [switch]$ForceHidden = $false,
        [ValidateSet('default','long','tree','columns')]
        [string]$Format = 'default',
        [int]$Depth = 2,
        [ValidateSet('Name','Size','Time','Type')]
        [string]$SortBy = 'Name',
        [bool]$SortDescending = $false,
        [bool]$ShowSizes = $true,
        [bool]$ShowPermissions = $false,
        [bool]$ShowOwner = $false
    )

    Show-XcdRecentBlock

    try {
        # Merge config with parameters (params take precedence)
        $showHidden = $script:XcdConfig.ShowHidden -or $ForceHidden
        $format = if ($PSBoundParameters.ContainsKey('Format')) { $Format } else { $script:XcdConfig.ListingFormat }
        $depth = if ($PSBoundParameters.ContainsKey('Depth')) { $Depth } else { $script:XcdConfig.TreeDepth }
        $sortBy = if ($PSBoundParameters.ContainsKey('SortBy')) { $SortBy } else { $script:XcdConfig.SortBy }
        $sortDesc = if ($PSBoundParameters.ContainsKey('SortDescending')) { $SortDescending } else { $script:XcdConfig.SortDescending }
        $showSizes = if ($PSBoundParameters.ContainsKey('ShowSizes')) { $ShowSizes } else { $script:XcdConfig.ShowSizes }
        $showPerms = if ($PSBoundParameters.ContainsKey('ShowPermissions')) { $ShowPermissions } else { $script:XcdConfig.ShowPermissions }
        $showOwner = if ($PSBoundParameters.ContainsKey('ShowOwner')) { $ShowOwner } else { $script:XcdConfig.ShowOwner }
        $humanReadable = $script:XcdConfig.HumanReadableSizes
        $useIcons = $script:XcdConfig.Icons

        # Get items
        $items = Get-ChildItem -Force:$showHidden -ErrorAction Stop

        # Sort items
        $items = Get-XcdSortedItem -Items $items -SortBy $sortBy -Descending $sortDesc

        # Porcelain v1 paths are relative to the repo root, including with -z.
        # -z keeps names literal, so quotes and the characters " -> " are not syntax.
        # A rename record is "XY <new>\0<old>\0": the path on the status record is the
        # new name, and the following field is the old name.
        $flatStatus = @{}
        $treeStatus = @{}
        if ($script:XcdConfig.GitStatus) {
            try {
                $prefix = git rev-parse --show-prefix 2>$null
                if ($LASTEXITCODE -eq 0) {
                    $prefix = @($prefix)[0]
                    if (-not $prefix) { $prefix = '' }
                    $prefix = ($prefix -replace '\\', '/').Trim()
                    $raw = git status --porcelain=v1 -z 2>$null
                    if ($LASTEXITCODE -eq 0 -and $raw) {
                        $text = if ($raw -is [System.Array]) { $raw -join "`n" } else { [string]$raw }
                        $parts = @($text -split ([char]0))
                        $index = 0
                        while ($index -lt $parts.Count) {
                            $entry = $parts[$index]
                            $index++
                            if (-not $entry -or $entry.Length -lt 4) { continue }
                            $code = $entry.Substring(0, 2)
                            $path = $entry.Substring(3)
                            if ($code.Contains('R') -or $code.Contains('C')) {
                                if ($index -lt $parts.Count) { $index++ }
                            }
                            $path = ($path -replace '\\', '/').TrimEnd('/')
                            if ($prefix -and $path.StartsWith($prefix)) {
                                $path = $path.Substring($prefix.Length)
                            }
                            elseif ($prefix) {
                                continue
                            }
                            if (-not $path) { continue }
                            if (-not $treeStatus.ContainsKey($path)) { $treeStatus[$path] = $code }
                            $name = ($path -split '/')[0]
                            if ($name -and -not $flatStatus.ContainsKey($name)) { $flatStatus[$name] = $code }
                        }
                    }
                }
            }
            catch {
                Write-Verbose "xcd: git status unavailable: $($_.Exception.Message)"
            }
        }
        $gitStatus = if ($format -eq 'tree') { $treeStatus } else { $flatStatus }

        # Get color scheme
        $colors = Get-XcdColorScheme -Scheme $script:XcdConfig.Colors

        # Build config hashtable for renderers
        $renderConfig = @{
            Icons               = $useIcons
            ShowSizes           = $showSizes
            HumanReadableSizes  = $humanReadable
            ShowPermissions     = $showPerms
            ShowOwner           = $showOwner
            TreeDepth           = $depth
        }

        # Dispatch to format renderer
        switch ($format) {
            'long'     { Format-XcdLongView -Items $items -GitStatus $gitStatus -Colors $colors -Config $renderConfig }
            'tree'     { Format-XcdTreeView -RootDir (Get-Item .) -GitStatus $gitStatus -Colors $colors -Config $renderConfig }
            'columns'  { Format-XcdColumnsView -Items $items -GitStatus $gitStatus -Config $renderConfig }
            default    { Format-XcdDefaultView -Items $items -GitStatus $gitStatus -Colors $colors -Config $renderConfig }
        }
    }
    catch {
        Write-Error "xcd: Failed to list directory: $($_.Exception.Message)"
        return 1
    }
}

function Invoke-XcdFile {
    param([string]$Path)

    $ext = [IO.Path]::GetExtension($Path).ToLowerInvariant()

    # Image files
    $imageExts = @('.png', '.jpg', '.jpeg', '.gif', '.bmp', '.webp', '.ico', '.tiff', '.tif', '.svg')
    if ($imageExts -contains $ext) {
        return Invoke-XcdImage -Path $Path
    }

    # Video files (mpv-first, bun-terminal-media-player fallback)
    $videoExts = @('.mp4', '.mkv', '.avi', '.mov', '.webm', '.m4v', '.wmv', '.flv', '.ogv', '.mpg', '.mpeg', '.3gp')
    if ($videoExts -contains $ext) {
        return Invoke-XcdVideo -Path $Path
    }

    if ($ext -eq '.md') {
        return Invoke-XcdMarkdown -Path $Path
    }

    # Try bat for syntax highlighting, fallback to Get-Content
    if (Get-Command bat -ErrorAction SilentlyContinue) {
        try { return bat --style=plain --color=always $Path }
        catch { Write-Verbose "xcd: $($_.Exception.Message)" }
    }
    if (Get-Command batcat -ErrorAction SilentlyContinue) {
        try { return batcat --style=plain --color=always $Path }
        catch { Write-Verbose "xcd: $($_.Exception.Message)" }
    }

    Get-Content -Path $Path -Raw
}

function Invoke-XcdImage {
    param([string]$Path)

    $viewer = $script:XcdConfig.ImageViewer

    if ($viewer -eq 'auto' -or $viewer -eq 'catimg') {
        if (Get-Command catimg -ErrorAction SilentlyContinue) {
            try { return catimg $Path }
            catch { Write-Verbose "xcd: $($_.Exception.Message)" }
        }
    }

    # Fallback: show file info
    $item = Get-Item $Path
    Write-Host "Image: $($item.Name) ($([math]::Round($item.Length/1KB,1)) KB)"
    Write-Host "Dimensions: Use catimg module for preview"
}

function Invoke-XcdVideo {
    param([string]$Path)

    $viewer = $script:XcdConfig.VideoViewer
    if (-not $viewer) { $viewer = 'auto' }

    if ($viewer -eq 'auto') {
        $viewerPriority = @('mpv', 'bun', 'system')
    }
    else {
        $viewerPriority = @($viewer)
    }

    foreach ($v in $viewerPriority) {
        if ($v -eq 'mpv') {
            if (Get-Command mpv -ErrorAction SilentlyContinue) {
                try { return & mpv $Path }
                catch { Write-Verbose "xcd: $($_.Exception.Message)" }
            }
            elseif ($viewer -ne 'auto') {
                Write-Error "xcd: mpv not found in PATH. Install with 'scoop install mpv'."
                return 1
            }
            continue
        }
        if ($v -eq 'bun') {
            $playerRoot = "$($script:XcdConfig.BunPlayerPath)"
            if ($playerRoot -like '~*') { $playerRoot = $playerRoot -replace '^~', $HOME }
            $playerRoot = $ExecutionContext.InvokeCommand.ExpandString($playerRoot)
            $playerEntry = Join-Path $playerRoot 'src/index.ts'
            if ((Get-Command bun -ErrorAction SilentlyContinue) -and (Test-Path $playerEntry)) {
                try { return & bun $playerEntry $Path }
                catch { Write-Verbose "xcd: $($_.Exception.Message)" }
            }
            elseif ($viewer -ne 'auto') {
                Write-Error "xcd: bun player not found. Clone to '$playerRoot' (git clone https://github.com/involvex/bun-terminal-media-player.git) and run 'bun install', requires bun."
                return 1
            }
            continue
        }
        if ($v -eq 'system') {
            try {
                Start-Process -FilePath $Path
                return
            }
            catch { Write-Verbose "xcd: $($_.Exception.Message)" }
            continue
        }
    }

    # Final fallback: file info + install hint (Windows-only bun player, cross-platform mpv)
    $item = Get-Item $Path -ErrorAction SilentlyContinue
    if ($item) {
        Write-Host "Video: $($item.Name) ($([math]::Round($item.Length/1MB,1)) MB)"
    }
    Write-Host "No video player found. Install mpv ('scoop install mpv') or set VideoViewer to 'system'."
}

function Invoke-XcdMarkdown {
    param([string]$Path)

    $viewer = $script:XcdConfig.MarkdownViewer

    # If auto, use priority order
    if ($viewer -eq 'auto') {
        $viewerPriority = @('glow', 'mdcat', 'bun', 'bat', 'cat')
    }
    else {
        $viewerPriority = @($viewer)
    }

    foreach ($v in $viewerPriority) {
        if ($v -eq 'cat') {
            Get-Content -Path $Path -Raw
            return
        }
        if ($v -eq 'bun') {
                try {
                    if ($IsWindows) {
                        & cmd.exe /c bun $Path
                    }
                    else {
                        bun $Path
                    }
                    return
                }
                catch { Write-Verbose "xcd: $($_.Exception.Message)" }
            }
        if (Get-Command $v -ErrorAction SilentlyContinue) {
            try {
                if ($v -eq 'bat' -or $v -eq 'batcat') {
                    return & $v --language=md --style=plain --color=always $Path
                }
                else {
                    return & $v $Path
                }
            }
            catch { Write-Verbose "xcd: $($_.Exception.Message)" }
        }
    }

    # Final fallback
    Get-Content -Path $Path -Raw
}

# ============================================================================
# Tab Completion (register when module is imported)
# ============================================================================

Register-ArgumentCompleter -CommandName xcd -ScriptBlock {
    param($commandName, $wordToComplete, $cursorPosition)
    # Register-ArgumentCompleter requires these parameters.
    $null = $commandName, $cursorPosition

    # Parameter name completions
    $paramNames = @(
        'Format', 'Depth', 'Long', 'Tree', 'Sort', 'Descending', 'Sizes', 'NoSizes',
        'EditConfig', 'ShowConfig', 'ShowScheme',
        'Recent', 'ClearHistory',
        'Path'
    )

    # Format values
    $formatValues = @('default','long','tree','columns')
    # Sort values
    $sortValues = @('Name','Size','Time','Type')

    $mediaExt = @(
        '.md',
        '.png', '.jpg', '.jpeg', '.gif', '.bmp', '.webp', '.ico', '.tiff', '.tif', '.svg',
        '.mp4', '.mkv', '.avi', '.mov', '.webm', '.m4v', '.wmv', '.flv', '.ogv', '.mpg', '.mpeg', '.3gp'
    )
    $dirs = @(Get-ChildItem -Directory -Force -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    # -Include does not filter unless the path has a wildcard, so match extensions here.
    $files = @(Get-ChildItem -File -Force -ErrorAction SilentlyContinue |
        Where-Object { $mediaExt -contains $_.Extension.ToLowerInvariant() } |
        Select-Object -ExpandProperty Name)

    $allItems = $dirs + $files + $paramNames + $formatValues + $sortValues

    $allItems | Where-Object { $_ -like "$wordToComplete*" } | ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
    }
}

Export-ModuleMember -Function xcd