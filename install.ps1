# install.ps1 - Customizable Terminal Bootstrapper
param(
    [switch]$Full,
    [switch]$Minimal,
    [switch]$Custom
)
$ErrorActionPreference = "Stop"
$gistBase = "https://githubusercontent.com<YOUR_USER>/<GIST_ID>/raw"











Write-Host "Installing CLI tools via winget..." -ForegroundColor Cyan
$packages = @(
    "JanDeDobbeleer.OhMyPosh",
    "ajeetdsouza.zoxide",
    "eza-community.eza",
    "sharkdp.bat",
    "junegunn.fzf",
    "Fastfetch-cli.Fastfetch"
)

foreach ($pkg in $packages) {
    winget install --id $pkg -e --accept-source-agreements --accept-package-agreements
}

Write-Host "Installing PowerShell modules..." -ForegroundColor Cyan
if (-not (Get-Module -ListAvailable -Name PSFzf)) {
    Install-Module -Name PSFzf -Scope CurrentUser -Force
}

Write-Host "Downloading Oh My Posh theme & PowerShell profile..." -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path "$HOME\.poshthemes" | Out-Null
Invoke-WebRequest "$gistBase/jens.omp.json" -OutFile "$HOME\.poshthemes\jens.omp.json"

New-Item -ItemType Directory -Force -Path (Split-Path $PROFILE) | Out-Null
Invoke-WebRequest "$gistBase/Microsoft.PowerShell_profile.ps1" -OutFile $PROFILE

Write-Host "`nDone! Restart your terminal or run '. `$PROFILE' to light the bonfire." -ForegroundColor Green
