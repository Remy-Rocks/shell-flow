# Profile.ps1

# ==========================================================================
#region    Configuration
# ==========================================================================

$ShellFlowCommon = [System.IO.Path]::Combine($HOME, '.config', 'shell-flow', 'lib', 'common.ps1')
if (Test-Path -LiteralPath $ShellFlowCommon) {
    . $ShellFlowCommon
    $ShellFlowPaths = Get-ShellFlowPaths
    $ShellFlowDir = $ShellFlowPaths.ConfigDir
    $ConfigPath = $ShellFlowPaths.ConfigPath
    $ModulesDir = $ShellFlowPaths.ModulesDir
    $ThemeFile = $ShellFlowPaths.ThemeFile
    $ThemeFolder = $ShellFlowPaths.ThemeDir
    $ThemePath = $ShellFlowPaths.ThemePath
}
else {
    # Fallback for fresh/isolated runs where lib/common.ps1 has not been deployed yet
    $ShellFlowDir = [System.IO.Path]::Combine($HOME, '.config', 'shell-flow')
    $ConfigPath = Join-Path $ShellFlowDir 'config.json'
    $ModulesDir = Join-Path $ShellFlowDir 'modules'
    $ThemeFile = 'shell-flow.omp.json'
    $ThemeFolder = [System.IO.Path]::Combine($HOME, '.poshthemes')
    $ThemePath = Join-Path $ThemeFolder $ThemeFile
}

$Config = $null
if (Test-Path -LiteralPath $ConfigPath) {
    try { $Config = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json }
    catch { Write-Warning 'Invalid config.json, using defaults.' }
}

# Exposed to modules through dot-sourcing
$EnableEnrichment = if ($null -ne $Config -and $null -ne $Config.features -and $null -ne $Config.features.enrichment) {
    [bool]$Config.features.enrichment
}
else {
    $true
}
$RepoBase = if ($null -ne $Config -and $Config.sourceUrl) {
    $Config.sourceUrl
}
else {
    'https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main'
}

#endregion =================================================================

# --------------------------------------------------------------------------
#region    1. Prompt & CLI Plugins
# --------------------------------------------------------------------------

# Oh My Posh Init
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    if (Test-Path -LiteralPath $ThemePath) {
        oh-my-posh init pwsh --config $ThemePath | Invoke-Expression
    }
    else {
        oh-my-posh init pwsh | Invoke-Expression
    }
}

# Smart 'z' folder jumping
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

# Modern 'ls' with icons and Git status
if (Get-Command eza -ErrorAction SilentlyContinue) {
    function Get-ChildItemPretty { eza --icons --group-directories-first @args }
    Set-Alias -Name ls -Value Get-ChildItemPretty
}

# Syntax-highlighted 'cat'
if (Get-Command bat -ErrorAction SilentlyContinue) {
    Set-Alias -Name cat -Value bat
}

# Fuzzy Finder (fzf) Tokyo Night theme & interactive keybindings
if (Get-Command fzf -ErrorAction SilentlyContinue) {
    $env:FZF_DEFAULT_OPTS = '--color=bg+:#283457,bg:#1A1B26,spinner:#7DCFFF,hl:#7AA2F7,fg:#C0CAF5,header:#565F89,info:#BB9AF7,pointer:#7DCFFF,marker:#9ECE6A,fg+:#C0CAF5,prompt:#7AA2F7,hl+:#7DCFFF'
    if (-not [Console]::IsOutputRedirected -and (Import-Module PSFzf -PassThru -ErrorAction SilentlyContinue)) {
        Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
    }
}

#endregion -----------------------------------------------------------------

# --------------------------------------------------------------------------
#region    2. PSReadLine & Autocompletion
# --------------------------------------------------------------------------

if (-not [Console]::IsOutputRedirected) {
    Set-PSReadLineOption -PredictionSource HistoryAndPlugin
    Set-PSReadLineOption -PredictionViewStyle InlineView

    Set-PSReadLineKeyHandler -Key Tab -Function Complete
    Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward

    Set-PSReadLineOption -Colors @{
        Command          = '#7AA2F7' # Soft Blue
        Parameter        = '#BB9AF7' # Lavender
        Operator         = '#7DCFFF' # Icy Cyan
        Variable         = '#C0CAF5' # Moonlight White
        String           = '#9ECE6A' # Muted Sage Green
        Number           = '#FF9E64' # Soft Amber
        Type             = '#2AC3DE' # Teal
        Comment          = '#565F89' # Slate Gray
        InlinePrediction = '#414868' # Subtle Autocomplete Ghost Text
    }
}

#endregion -----------------------------------------------------------------

# --------------------------------------------------------------------------
#region    3. Load Custom Modules
# --------------------------------------------------------------------------

if (Test-Path -LiteralPath $ModulesDir) {
    Get-ChildItem -LiteralPath $ModulesDir -Filter '*.ps1' | Sort-Object Name | ForEach-Object {
        try { . $_.FullName }
        catch { Write-Warning "Failed to load module '$($_.Name)': $($_.Exception.Message)" }
    }
}

#endregion -----------------------------------------------------------------

# --------------------------------------------------------------------------
#region    4. Startup
# --------------------------------------------------------------------------

if (Get-Command fastfetch -ErrorAction SilentlyContinue) {
    Set-Alias -Name ff -Value fastfetch
    if ($EnableEnrichment) {
        fastfetch
    }
}

#endregion -----------------------------------------------------------------