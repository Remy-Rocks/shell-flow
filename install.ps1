# install.ps1 - Customizable Terminal Bootstrapper
param(
    [switch]$Full,
    [switch]$Minimal,
    [switch]$Custom
)
$ErrorActionPreference = "Stop"

#region Configuration

$GistBase = "https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw"
$SchemaURL = "https://raw.githubusercontent.com/<YOUR_USER>/<GIST_ID>/main/schema.json"
$ThemeFile = "jens.omp.json"
$ProfileFile = "Microsoft.PowerShell_profile.ps1"
$ThemeTargetFolder = "$HOME\.poshthemes"
$ThemeTargetPath = Join-Path $ThemeTargetFolder $ThemeFile
$ConfigDir = "$HOME\.config\shell-flow\"
$ConfigPath = Join-Path $ConfigDir "config.json"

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
    Write-Host "  [1] Full Basekit (Recommended - all tools + enrichment)"
    Write-Host "  [2] Minimal (Core CLI tools only)"
    Write-Host "  [3] Custom (Pick packages & enrichment manually)"
    $choice = Read-Host "Selection [1/2/3] (Default: 1)"

    switch ($choice) {
        "2" { $Minimal = $true }
        "3" { $Custom = $true }
        default { $Full = $true }
    }
}

$toInstall = @()
$enableEnrichment = $true
$installFont = $true

if ($Full) {
    $toInstall = $corePackages + $extraPackages
    $enableEnrichment = $true
    $installFont = $true
}
elseif ($Minimal) {
    $toInstall = $corePackages
    $enableEnrichment = $false
    $installFont = $false
}
else {
    foreach ($pkg in ($corePackages + $extraPackages)) {
        $ans = Read-Host "Install $($pkg.Name)? [Y/n]"
        if ($ans -eq "" -or $ans -match "^[yY]") {
            $toInstall += $pkg
        }
    }
    $fontAns = Read-Host "Install CaskaydiaCove Nerd Font? [Y/n]"
    $installFont = ($fontAns -eq "" -or $fontAns -match "^[yY]")

    $enrichAns = Read-Host "Enable Enrichment (fastfetch startup & bonfire command)? [Y/n]"
    $enableEnrichment = ($enrichAns -eq "" -or $enrichAns -match "^[yY]")
}

# Install selected winget packages
foreach ($pkg in $toInstall) {
    Write-Host "Installing $($pkg.Name)..." -ForegroundColor Cyan
    winget install --id $pkg.Id -e --accept-source-agreements --accept-package-agreements
}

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

# Maak alleen een nieuwe config als die nog niet bestaat
if (-not (Test-Path $ConfigPath)) {
    $defaultConfig = @{
        "schema"  = $SchemaURL
        version   = "0.1.1"
        sourceUrl = $GistBase
        features  = @{
            enrichment = [bool]$enableEnrichment
        }
    }

    # Ensure configuration directory exists
    New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null
    
    # Save default configuration to JSON file
    $defaultConfig | ConvertTo-Json -Depth 3 | Set-Content -Path $ConfigPath -Encoding UTF8
}

# Ensure target directories exist
New-Item -ItemType Directory -Force -Path $ThemeTargetFolder | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path $PROFILE) | Out-Null

# Check if running from a local folder
$isLocal = $false
if ($PSScriptRoot) {
    $localTheme = Join-Path $PSScriptRoot $ThemeFile
    $localProfile = Join-Path $PSScriptRoot $ProfileFile
    $isLocal = (Test-Path $localTheme) -and (Test-Path $localProfile)
}

if ($isLocal) {
    Write-Host "Installing Oh My Posh theme from local files..." -ForegroundColor Cyan
    Copy-Item $localTheme $ThemeTargetPath -Force

    Write-Host "Installing local PowerShell profile..." -ForegroundColor Cyan
    Copy-Item $localProfile -Destination $PROFILE -Force
}
else {
    Write-Host "Downloading Oh My Posh theme from Gist..." -ForegroundColor Cyan
    Invoke-WebRequest "$GistBase/$ThemeFile" -OutFile $ThemeTargetPath

    Write-Host "Downloading PowerShell profile from Gist..." -ForegroundColor Cyan
    Invoke-WebRequest "$GistBase/$ProfileFile" -OutFile $PROFILE
}

#endregion

Write-Host "`nSetup complete! Run '. `$PROFILE' to reload." -ForegroundColor Green
