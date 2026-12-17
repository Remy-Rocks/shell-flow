# install.ps1 - Customizable Terminal Bootstrapper
param(
    [switch]$Full,
    [switch]$Minimal,
    [switch]$Custom
)

if ($PSVersionTable.PSVersion -lt [version]'7.2') {
    Write-Host "PowerShell 7.2+ is vereist. Voer 'winget install Microsoft.PowerShell' uit en start opnieuw in pwsh." -ForegroundColor Yellow
    return
}

$ErrorActionPreference = "Stop"

#region Configuration

$RepoBase = "https://raw.githubusercontent.com/<YOUR_USER>/<YOUR_REPO>/main"
$SchemaURL = "$RepoBase/schema.json"

$ThemeFile = "shell-flow.omp.json"
$ThemeTargetFolder = "$HOME\.poshthemes"
$ThemeTargetPath = Join-Path $ThemeTargetFolder $ThemeFile

$ConfigDir = "$HOME\.config\shell-flow"
$ModulesDir = Join-Path $ConfigDir "modules"
$ConfigPath = Join-Path $ConfigDir "config.json"

$fastfetchTarget = "$HOME\.config\fastfetch"
$gitTarget = "$HOME\.config\git"

# Zoek Windows Terminal LocalState map (Stable of Preview)
$WtPackage = Get-Item "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal*" -ErrorAction SilentlyContinue | Select-Object -First 1
$WtTargetDir = if ($WtPackage) { Join-Path $WtPackage.FullName "LocalState" } else { $null }

# Lokale clone of remote installatie?
$isLocal = $false
if ($PSScriptRoot) {
    $isLocal = (Test-Path (Join-Path $PSScriptRoot "config\.poshthemes\$ThemeFile")) -and
    (Test-Path (Join-Path $PSScriptRoot "pwsh\profile.ps1"))
}

#endregion

#region Helpers

function Backup-File {
    param([string]$Path)
    if (Test-Path $Path) {
        # yyyyMMdd sorteert correct en bevat geen tekens die in bestandsnamen verboden zijn
        $backupPath = "$Path.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item $Path -Destination $backupPath -Force
        Write-Host "Backup opgeslagen > $backupPath" -ForegroundColor DarkGray
    }
}

# Kopieert uit de lokale clone, of downloadt van GitHub
function Get-RepoFile {
    param([string]$Source, [string]$Destination)
    New-Item -ItemType Directory -Force -Path (Split-Path $Destination) | Out-Null
    if ($isLocal) {
        Copy-Item (Join-Path $PSScriptRoot $Source) -Destination $Destination -Force
    }
    else {
        Invoke-WebRequest "$RepoBase/$Source" -OutFile $Destination
    }
}

function Read-YesNo {
    param([string]$Question)
    $answer = Read-Host "$Question [Y/n]"
    return ($answer -eq "" -or $answer -match "^[yY]")
}

#endregion

#region Packages

$corePackages = @(
    @{ Id = "JanDeDobbeleer.OhMyPosh"; Name = "Oh My Posh (Prompt)" },
    @{ Id = "ajeetdsouza.zoxide"; Name = "zoxide (Smart cd)" },
    @{ Id = "eza-community.eza"; Name = "eza (Modern ls)" },
    @{ Id = "sharkdp.bat"; Name = "bat (Syntax cat)" },
    @{ Id = "junegunn.fzf"; Name = "fzf (Fuzzy Finder)" }
)

$extraPackages = @(
    @{ Id = "Fastfetch-cli.Fastfetch"; Name = "fastfetch (System Info)" }
)

# Determine install mode if no flag was passed
if (-not ($Full -or $Minimal -or $Custom)) {
    Write-Host "`nChoose installation mode:" -ForegroundColor Cyan
    Write-Host "  [1] Full Basekit (Recommended - all tools + configs + enrichment)"
    Write-Host "  [2] Minimal (Core CLI tools only)"
    Write-Host "  [3] Custom (Pick packages, configs & enrichment manually)"
    $choice = Read-Host "Selection [1/2/3] (Default: 1)"

    switch ($choice) {
        "2" { $Minimal = $true }
        "3" { $Custom = $true }
        default { $Full = $true }
    }
}

$toInstall = @()

if ($Full) {
    # Deze vars opslaan in (of twee) collecties om te loopen? lijkt me beter qua onderhoud?
    $toInstall = $corePackages + $extraPackages
    $enableEnrichment = $true
    $installFont = $true
    $installTerminal = $true
    $installGitConfig = $true
}
elseif ($Minimal) {
    $toInstall = $corePackages
    $enableEnrichment = $false
    $installFont = $false
    $installTerminal = $false
    $installGitConfig = $false
}
else {
    foreach ($pkg in ($corePackages + $extraPackages)) {
        if (Read-YesNo "Install $($pkg.Name)?") { $toInstall += $pkg }
    }
    $installFont = Read-YesNo "Install CaskaydiaCove Nerd Font?"
    $enableEnrichment = Read-YesNo "Enable Enrichment (fastfetch startup & bonfire command)?"
    $installTerminal = Read-YesNo "Install Windows Terminal settings?"
    $installGitConfig = Read-YesNo "Install Git configuration?"
}

foreach ($pkg in $toInstall) {
    Write-Host "Installing $($pkg.Name)..." -ForegroundColor Cyan
    winget install --id $pkg.Id -e --accept-source-agreements --accept-package-agreements
}

# Update PATH (hier of later in het script?)
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
            
# Optional Nerd Font installation via oh-my-posh
if ($installFont -and (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
    Write-Host "Installing CaskaydiaCove NF..." -ForegroundColor Cyan
    oh-my-posh font install CaskaydiaCove
}

# Install PSFzf if fzf is installed or selected
if ((Get-Command fzf -ErrorAction SilentlyContinue) -or ($toInstall.Id -contains "junegunn.fzf")) {
    if (-not (Get-Module -ListAvailable -Name PSFzf)) {
        Write-Host "Installing PSFzf PowerShell module..." -ForegroundColor Cyan
        Install-Module -Name PSFzf -Scope CurrentUser -Force
    }
}

#endregion

#region Installation

# config.json aanmaken of bijwerken
New-Item -ItemType Directory -Force -Path $ConfigDir, $ModulesDir | Out-Null

if (Test-Path $ConfigPath) {
    $config = Get-Content $ConfigPath -Raw | ConvertFrom-Json
    $config.version = "0.2.0"
    $config.sourceUrl = $RepoBase
    $config.features.enrichment = [bool]$enableEnrichment
}
else {
    $config = [ordered]@{
        "`$schema" = $SchemaURL
        version    = "0.2.0"
        sourceUrl  = $RepoBase
        features   = @{ enrichment = [bool]$enableEnrichment }
    }
}
$config | ConvertTo-Json -Depth 3 | Set-Content -Path $ConfigPath -Encoding UTF8

$sourceText = if ($isLocal) { "local repository" } else { "GitHub" }
Write-Host "Deploying files from $sourceText..." -ForegroundColor Cyan

# Profiel, thema en modules
Backup-File $PROFILE
Get-RepoFile "config/.poshthemes/$ThemeFile" $ThemeTargetPath
Get-RepoFile "pwsh/profile.ps1" $PROFILE

foreach ($mod in @("dotnet.ps1", "git.ps1", "system.ps1")) {
    # weer collectie maken en loopen?
    Get-RepoFile "pwsh/modules/$mod" (Join-Path $ModulesDir $mod)
}

# Fastfetch config (lokaal: hele map, inclusief logo's)
# waarom enkel lokaal?
if ($toInstall.Id -contains "Fastfetch-cli.Fastfetch") {
    Backup-File "$fastfetchTarget\config.jsonc"
    if (-not $isLocal) {
        Get-RepoFile "config/fastfetch/config.jsonc" "$fastfetchTarget\config.jsonc"
    }
    elseif (Test-Path "$PSScriptRoot\config\fastfetch") {
        New-Item -ItemType Directory -Force -Path $fastfetchTarget | Out-Null
        Copy-Item "$PSScriptRoot\config\fastfetch\*" -Destination $fastfetchTarget -Recurse -Force
    }
}

# Windows Terminal settings & HLSL shader
if ($installTerminal -and $WtTargetDir) {
    $wtSettings = "config/terminal/Win.Terminal.Settings.json"
    $shader = "config/.poshthemes/shaders/irithyll_snow.hlsl"
    
    if (-not $isLocal -or (Test-Path (Join-Path $PSScriptRoot $wtSettings))) {
        Backup-File "$WtTargetDir\settings.json"
        Get-RepoFile $wtSettings "$WtTargetDir\settings.json"
    }
    if (-not $isLocal -or (Test-Path (Join-Path $PSScriptRoot $shader))) {
        Get-RepoFile $shader "$WtTargetDir\shaders\irithyll_snow.hlsl"
    }
}

# Git config
if ($installGitConfig) {
    #TODO: use "git config --global include.path "~/.config/shell-flow/git/config".
    # idk what the best ux would be but we can also ask them their creds and fill in .personal, and append an includeif if they do etc.
    foreach ($gitFile in @("config")) {
        if (-not $isLocal -or (Test-Path "$PSScriptRoot\config\git\$gitFile")) {
            Backup-File "$gitTarget\$gitFile"
            Get-RepoFile "config/git/$gitFile" "$gitTarget\$gitFile"
        }
    }
}

#endregion

Write-Host "`nSetup complete! Run '. `$PROFILE' to reload." -ForegroundColor Green