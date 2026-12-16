# install.ps1 - Customizable Terminal Bootstrapper
param(
    [switch]$Full,
    [switch]$Minimal,
    [switch]$Custom
)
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
        if ($ans -eq "" -or $ans -match "^[yY]") { $toInstall += $pkg }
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

# Update PATH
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

# Generate config.json if it doesn't exist
if (-not (Test-Path $ConfigPath)) {
    $defaultConfig = @{
        "`$schema" = $SchemaURL
        version    = "0.2.0"
        sourceUrl  = $RepoBase
        features   = @{
            enrichment = [bool]$enableEnrichment
        }
    }

    New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null
    $defaultConfig | ConvertTo-Json -Depth 3 | Set-Content -Path $ConfigPath -Encoding UTF8
}

# Ensure target directories exist
New-Item -ItemType Directory -Force -Path $ThemeTargetFolder, $ModulesDir, (Split-Path $PROFILE) | Out-Null

# Detect local repository execution
$isLocal = $false
if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
    $localTheme = Join-Path $PSScriptRoot ".config\.poshthemes\$ThemeFile"
    $localProfile = Join-Path $PSScriptRoot "pwsh\profile.ps1"
    $localModules = Join-Path $PSScriptRoot "pwsh\modules"
    $isLocal = (Test-Path $localTheme) -and (Test-Path $localProfile)
}

if ($isLocal) {
    Write-Host "Deploying files from local repository..." -ForegroundColor Cyan
    Copy-Item $localTheme -Destination $ThemeTargetPath -Force
    Copy-Item $localProfile -Destination $PROFILE -Force
    Copy-Item "$localModules\*.ps1" -Destination $ModulesDir -Force

    # Deploy Fastfetch & Git configs if present
    $localFastfetch = Join-Path $PSScriptRoot ".config\fastfetch"
    if (Test-Path $localFastfetch) {
        Copy-Item $localFastfetch -Destination "$HOME\.config\" -Recurse -Force
    }

    $localGit = Join-Path $PSScriptRoot ".config\git"
    if (Test-Path $localGit) {
        Copy-Item $localGit -Destination "$HOME\.config\" -Recurse -Force
    }
}
else {
    Write-Host "Downloading files from GitHub..." -ForegroundColor Cyan
    Invoke-WebRequest "$RepoBase/.config/.poshthemes/$ThemeFile" -OutFile $ThemeTargetPath
    Invoke-WebRequest "$RepoBase/pwsh/profile.ps1" -OutFile $PROFILE

    foreach ($mod in @("dotnet.ps1", "git.ps1", "system.ps1")) {
        Invoke-WebRequest "$RepoBase/pwsh/modules/$mod" -OutFile (Join-Path $ModulesDir $mod)
    }
}

#endregion

Write-Host "`nSetup complete! Run '. `$PROFILE' to reload." -ForegroundColor Green
