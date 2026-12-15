# Microsoft.PowerShell_profile.ps1

# ==========================================================================
#    Table of Contents
# ==========================================================================
# 1. Modules & Plugins
# 2. Autocompletion
# 3. Aliases & Shortcuts
# 4. 
# ==========================================================================


# --------------------------------------------------------------------------
#    1. Modules & Plugins
# --------------------------------------------------------------------------

# oh-my-posh Init
oh-my-posh init pwsh --config "$HOME\.poshthemes\jens.omp.json" | Invoke-Expression

# Load File & Folder Icons (if installed)
if (Get-Module -ListAvailable -Name Terminal-Icons) {
    Import-Module Terminal-Icons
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
$env:FZF_DEFAULT_OPTS = "--color=bg+:#283457,bg:#1A1B26,spinner:#7DCFFF,hl:#7AA2F7,fg:#C0CAF5,header:#565F89,info:#BB9AF7,pointer:#7DCFFF,marker:#9ECE6A,fg+:#C0CAF5,prompt:#7AA2F7,hl+:#7DCFFF"
if (Get-Module -ListAvailable -Name PSFzf) {
    Import-Module PSFzf
    Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
}

# --------------------------------------------------------------------------
#    2. Autocompletion
# --------------------------------------------------------------------------

#  Smart History Autocomplete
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
Register-ArgumentCompleter -Native -CommandName dotnet -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)
    dotnet complete --position $cursorPosition "$commandAst" | ForEach-Object {
        [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_)
    }
}

# --------------------------------------------------------------------------
#    3. Aliases & Shortcuts
# --------------------------------------------------------------------------

Set-Alias ff fastfetch


# C#.NET

# .NET Shortcuts
function dr { dotnet run @args }
function dw { dotnet watch run @args }
function dt { dotnet test @args }
function db { dotnet build @args }

# Entity Framework Core Shortcuts
# function efadd { param($name) dotnet ef migrations add $name }
# function efup { dotnet ef database update }

# Commands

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

# Tijdelijke C# Sandbox
function scratch {
    $dir = "$env:TEMP\csharp-scratch-$(Get-Random)"
    dotnet new console -o $dir | Out-Null
    Set-Location $dir
    sln
}

# Welke app blokkeert mijn poort?
function port {
    param([int]$p)
    Get-NetTCPConnection -LocalPort $p -ErrorAction SilentlyContinue | 
    Select-Object LocalPort, State, @{Name = "Process"; Expression = { (Get-Process -Id $_.OwningProcess).ProcessName } }
}

# GIT

# Snelle GIT shortcuts
function gs { git status }
function ga {
    if ($args) { git add @args }
    else { git add . }
}
function commit { param($m) git commit -m "$m" }
function push { git push @args }
function pull { git pull @args } 
function check { git checkout @args }
function glog { git log --decorate --simplify-by-decoration --graph --oneline }
# if (Get-Command lazygit -ErrorAction SilentlyContinue) { Set-Alias -Name lg -Value lazygit }

# --------------------------------------------------------------------------
#    4. Enrichment
# --------------------------------------------------------------------------

function bonfire {
    Clear-Host
    Write-Host "`n        (  .      )" -ForegroundColor DarkYellow
    Write-Host "         )   (    )" -ForegroundColor Yellow
    Write-Host "        (  🔥  )  )" -ForegroundColor Red
    Write-Host "       -----------" -ForegroundColor DarkGray
    Write-Host "    [ BONFIRE LIT ]" -ForegroundColor Yellow
    Write-Host "   Progress saved. Take a break, Ashen One.`n" -ForegroundColor Cyan
}


# STARTUP
fastfetch
