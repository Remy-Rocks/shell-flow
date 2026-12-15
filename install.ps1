# install.ps1 - Customizable Terminal Bootstrapper
param(
    [switch]$Full,
    [switch]$Minimal,
    [switch]$Custom
)
$ErrorActionPreference = "Stop"
$GistBase = "https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw"
$ThemeName = "jens.omp.json"
$ThemeTargetFolder = "$HOME\.poshthemes\"
$ThemeTargetPath = Join-Path $ThemeTargetFolder $ThemeName
$localTheme = Join-Path $PSScriptRoot $ThemeName # of @ThemeName ?
$localProfile = Join-Path $PSScriptRoot "Microsoft.PowerShell_profile.ps1"

#region Packages


# Core packages vs. optional extras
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
    $fontAns = Read-Host "Install Powerline Fonts? [Y/n]"
    $installFont = ($fontAns -eq "" -or $fontAns -match "^[yY]")

    $enrichAns = Read-Host "Enable Enrichment (bonfire command & fastfetch startup)? [Y/n]"
    $enableEnrichment = ($enrichAns -eq "" -or $enrichAns -match "^[yY]")
}

# Install selected winget packages
foreach ($pkg in $toInstall) {
    Write-Host "Installing $($pkg.Name)..." -ForegroundColor Cyan
    winget install --id $pkg.Id -e --accept-source-agreements --accept-package-agreements
}

# Optional Nerd Font installation via oh-my-posh
if ($installFont -and (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
    Write-Host "Installing caskaydiacove NF..." -ForegroundColor Cyan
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


# Save user preferences for the profile to read
# $config = @{
#     Enrichment = $enableEnrichment
# }
# $config | ConvertTo-Json | Set-Content "$HOME\.config\jens-config.json" # Liever deze standaard loc right? Trouwens niet beter env variable maken of in profile?

# Install Oh my Posh theme

# Ensure the target directory exists
New-Item -ItemType Directory -Force -Path $ThemeTargetFolder | Out-Null # what if this directory amready exists?
New-Item -ItemType Directory -Force -Path (Split-Path $PROFILE) | Out-Null

# Install theme and profile from local files if possible, otherwise download from Gist
if ($PSScriptRoot -and (Test-Path $localTheme) -and (Test-Path $localProfile)) {
    Write-Host "Installing Oh My Posh theme..." -ForegroundColor Cyan
    Copy-Item $localTheme $ThemeTargetPath -Force

    Write-Host "Installing PowerShell profile..." -ForegroundColor Cyan
    Copy-Item $localProfile $PROFILE -Force
}
else {
    Write-Host "Installing Oh My Posh theme..." -ForegroundColor Cyan
    Invoke-WebRequest "$GistBase/$ThemeName" -OutFile $ThemeTargetPath

    Write-Host "Installing PowerShell profile..." -ForegroundColor Cyan
    Invoke-WebRequest "$GistBase/Microsoft.PowerShell_profile.ps1" -OutFile $PROFILE
}

# Update the profile with user preferences (getting the content from profile here seems redundant)
$profileContent = $profileContent -replace '\$EnableEnrichment\s*=\s*\$(true|false)', "`$EnableEnrichment = `$$enableEnrichment"
$profileContent = $profileContent -replace '\$GistBase\s*=\s*".*?"', "`$GistBase = `"$gistBase`""
Set-Content -Path $PROFILE -Value $PROFILE -Encoding UTF8

#endregion

Write-Host "`nSetup complete! Run '. `$PROFILE' to reload." -ForegroundColor Green
