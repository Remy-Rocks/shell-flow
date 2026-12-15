# Microsoft.PowerShell_profile.ps1

# ==========================================================================
#region    Configuration (Managed by install.ps1)
# ==========================================================================

$EnableEnrichment = $true
$GistBase = "https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw"
$ThemeName = "jens.omp.json"
$ThemeFolder = "$HOME\.poshthemes\"
$ThemePath = Join-Path $ThemeFolder $ThemeName

#endregion =================================================================

# ==========================================================================
#region    Table of Contents
# ==========================================================================

# 1. Modules & Plugins
# 2. Autocompletion
# 3. Aliases & Shortcuts
# 4. Maintenance & Enrichment
# 5. STARTUP

#endregion =================================================================

# --------------------------------------------------------------------------
#region    1. Modules & Plugins
# --------------------------------------------------------------------------

# oh-my-posh Init
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    $ThemePath = "$Themepath"
    if (Test-Path $ThemePath) {
        oh-my-posh init pwsh --config $ThemePath | Invoke-Expression
    }
    else {
        oh-my-posh init pwsh | Invoke-Expression
    }
}

# Smart 'z' folder jumping (replaces cd)
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

# Modern 'ls' with icons and Git status (replaces default ls)
if (Get-Command eza -ErrorAction SilentlyContinue) {
    function Get-ChildItemPretty { eza --icons --group-directories-first @args }
    Set-Alias -Name ls -Value Get-ChildItemPretty -Option AllScope
}

# Syntax-highlighted 'cat' using bat
if (Get-Command bat -ErrorAction SilentlyContinue) {
    Set-Alias -Name cat -Value bat -Option AllScope
}

# Fuzzy Finder (fzf) default options for colors
if (Get-Command fzf -ErrorAction SilentlyContinue) {
    $env:FZF_DEFAULT_OPTS = "--color=bg+:#283457,bg:#1A1B26,spinner:#7DCFFF,hl:#7AA2F7,fg:#C0CAF5,header:#565F89,info:#BB9AF7,pointer:#7DCFFF,marker:#9ECE6A,fg+:#C0CAF5,prompt:#7AA2F7,hl+:#7DCFFF"
    if (Import-Module PSFzf -PassThru -ErrorAction SilentlyContinue) {
        Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
    }
}

#endregion -----------------------------------------------------------------

# --------------------------------------------------------------------------
#region    2. Autocompletion
# --------------------------------------------------------------------------

# Smart History Autocomplete
Set-PSReadLineOption -PredictionSource HistoryAndPlugin
Set-PSReadLineOption -PredictionViewStyle InlineView
Set-PSReadLineKeyHandler -Key Tab -Function Complete
Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward

# Match Typed Command Colors to Tokyo Night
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

# Enable dotnet CLI Autocomplete
if (Get-Command dotnet -ErrorAction SilentlyContinue) {
    Register-ArgumentCompleter -Native -CommandName dotnet -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        dotnet complete --position $cursorPosition "$commandAst" | ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }
}

# Enable Git Branch & Tag Autocomplete
if (Get-Command git -ErrorAction SilentlyContinue) {
    Register-ArgumentCompleter -CommandName glog, check, push, pull -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        
        # Ask Git for all local/remote branches and tags
        git for-each-ref --format="%(refname:short)" refs/heads refs/remotes refs/tags 2>$null |
        Where-Object { $_ -like "$wordToComplete*" } |
        ForEach-Object {
            [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
        }
    }
}

#endregion -----------------------------------------------------------------

# --------------------------------------------------------------------------
#region    3. Aliases & Shortcuts
# --------------------------------------------------------------------------

# C#.NET
if (Get-Command dotnet -ErrorAction SilentlyContinue) {
    # .NET Shortcuts
    function dr { dotnet run @args }
    function dw { dotnet watch run @args }
    function dt { dotnet test @args }
    function db { dotnet build @args }

    # Entity Framework Core Shortcuts
    # function efadd { param($name) dotnet ef migrations add $name }
    # function efup { dotnet ef database update }

    # Tijdelijke C# Sandbox
    function scratch {
        $dir = "$env:TEMP\csharp-scratch-$(Get-Random)"
        dotnet new console -o $dir | Out-Null
        Set-Location $dir
        sln
    }
}

# Solution Opener
function sln {
    $solution = Get-ChildItem -Filter *.sln -Recurse -Depth 2 | Select-Object -First 1
    if ($solution) {
        Write-Host "Opening $($solution.Name)..." -ForegroundColor Cyan
        Start-Process $solution.FullName
    }
    else {
        Write-Host "Geen .sln bestand gevonden in deze map." -ForegroundColor Yellow
    }
}

# Welke app blokkeert mijn poort?
function port {
    param([int]$p)
    Get-NetTCPConnection -LocalPort $p -ErrorAction SilentlyContinue | 
    Select-Object LocalPort, State, @{Name = "Process"; Expression = { (Get-Process -Id $_.OwningProcess).ProcessName } }
}

# GIT
if (Get-Command git -ErrorAction SilentlyContinue) {
    # Snelle GIT shortcuts
    function gs { git status @args }
    function ga {
        if ($args) { git add @args }
        else { git add . }
    }
    function commit { git commit -m "$args" }
    function push { git push @args }
    function pull { git pull @args } 
    function check { git checkout @args }
    function glog {
        param(
            [switch]$s,
            [Parameter(ValueFromRemainingArguments)]
            $rest
        )

        $gitArgs = @('log', '--decorate', '--graph', '--oneline')
        if ($s) { $gitArgs += '--simplify-by-decoration' }

        git @gitArgs @rest
    }
}

# if (Get-Command lazygit -ErrorAction SilentlyContinue) { Set-Alias -Name lg -Value lazygit }

#endregion -----------------------------------------------------------------

# --------------------------------------------------------------------------
#region    4. Maintenance & Enrichment
# --------------------------------------------------------------------------


function FlowUpdate {
    Write-Host "Updating theme and profile from Gist..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Force -Path "$ThemeFolder" | Out-Null
    Invoke-WebRequest "$GistBase/jens.omp.json" -OutFile "$ThemePath"

    $newProfile = (Invoke-WebRequest "$GistBase/Microsoft.PowerShell_profile.ps1").Content
    $newProfile = $newProfile -replace '\$EnableEnrichment\s*=\s*\$(true|false)', "`$EnableEnrichment = `$$EnableEnrichment"
    $newProfile = $newProfile -replace '\$GistBase\s*=\s*".*?"', "`$GistBase = `"$GistBase`""
    Set-Content -Path $PROFILE -Value $newProfile -Encoding UTF8

    Write-Host "Updated! Reloading profile..." -ForegroundColor Green
    . $PROFILE
}

# $jensConfig = if (Test-Path "$HOME\.config\jens-config.json") {
#     Get-Content "$HOME\.config\jens-config.json" | ConvertFrom-Json
# }
# else {
#     [PSCustomObject]@{ Enrichment = $true } # hoe wordt dit dan doorgegeven/gebruikt? 
# }

if ($EnableEnrichment) {
    function bonfire {
        Clear-Host
        Write-Host "`n        (  .      )" -ForegroundColor DarkYellow
        Write-Host "         )   (    )" -ForegroundColor Yellow
        Write-Host "        (  🔥  )  )" -ForegroundColor Red
        Write-Host "       -----------" -ForegroundColor DarkGray
        Write-Host "    [ BONFIRE LIT ]" -ForegroundColor Yellow
        Write-Host "   Progress saved. Take a break, Ashen One.`n" -ForegroundColor Cyan
    }
}

#endregion -----------------------------------------------------------------


# --------------------------------------------------------------------------
#region    5. STARTUP
# --------------------------------------------------------------------------

if (Get-Command fastfetch -ErrorAction SilentlyContinue) {
    Set-Alias ff fastfetch
    fastfetch
}

#endregion -----------------------------------------------------------------
