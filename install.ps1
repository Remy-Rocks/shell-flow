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

# Zoek Windows Terminal LocalState map (Stable of Preview)
$WtPackage = Get-ChildItem "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal*" -ErrorAction SilentlyContinue | Select-Object -First 1
$WtTargetDir = if ($WtPackage) { Join-Path $WtPackage.FullName "LocalState" } else { $null }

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

# Maak of update config.json zodat gekozen opties (zoals enrichment) bij herinstallatie worden toegepast
New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null

if (Test-Path $ConfigPath) {
    $existingConfig = Get-Content $ConfigPath -Raw | ConvertFrom-Json
    $existingConfig.version = "0.2.0"
    $existingConfig.sourceUrl = $RepoBase
    $existingConfig.features.enrichment = [bool]$enableEnrichment
    $existingConfig | ConvertTo-Json -Depth 3 | Set-Content -Path $ConfigPath -Encoding UTF8
}
else {
    $defaultConfig = @{
        "`$schema" = $SchemaURL
        version    = "0.2.0"
        sourceUrl  = $RepoBase
        features   = @{
            enrichment = [bool]$enableEnrichment
        }
    }
    $defaultConfig | ConvertTo-Json -Depth 3 | Set-Content -Path $ConfigPath -Encoding UTF8
}

# Backup bestaand PowerShell profiel indien aanwezig
if (Test-Path $PROFILE) {
    $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $backupPath = "$PROFILE.bak-$timestamp"
    Copy-Item -Path $PROFILE -Destination $backupPath -Force
    Write-Host "Backup van bestaand profiel opgeslagen op: $backupPath" -ForegroundColor DarkGray
}

# Zorg dat doel-mappen bestaan
$fastfetchTarget = "$HOME\.config\fastfetch"
$gitTarget = "$HOME\.config\git"
New-Item -ItemType Directory -Force -Path $ThemeTargetFolder, $ModulesDir, $fastfetchTarget, $gitTarget, (Split-Path $PROFILE) | Out-Null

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

    # Fastfetch & Git configs
    if (Test-Path "$PSScriptRoot\.config\fastfetch") {
        Copy-Item "$PSScriptRoot\.config\fastfetch\*" -Destination $fastfetchTarget -Recurse -Force
    }
    if (Test-Path "$PSScriptRoot\.config\git") {
        Copy-Item "$PSScriptRoot\.config\git\*" -Destination $gitTarget -Recurse -Force
    }

    # Windows Terminal settings & HLSL shader
    if ($WtTargetDir) {
        $wtSettingsSource = "$PSScriptRoot\.config\terminal\Win.Terminal.Settings.json"
        if (Test-Path $wtSettingsSource) {
            if (Test-Path "$WtTargetDir\settings.json") {
                Copy-Item "$WtTargetDir\settings.json" "$WtTargetDir\settings.json.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')" -Force
            }
            Copy-Item $wtSettingsSource -Destination "$WtTargetDir\settings.json" -Force
        }

        $shaderSource = "$PSScriptRoot\.config\.poshthemes\shaders\irithyll_snow.hlsl"
        if (Test-Path $shaderSource) {
            New-Item -ItemType Directory -Force -Path "$WtTargetDir\shaders" | Out-Null
            Copy-Item $shaderSource -Destination "$WtTargetDir\shaders\irithyll_snow.hlsl" -Force
        }
    }
}
else {
    Write-Host "Downloading files from GitHub..." -ForegroundColor Cyan
    Invoke-WebRequest "$RepoBase/.config/.poshthemes/$ThemeFile" -OutFile $ThemeTargetPath
    Invoke-WebRequest "$RepoBase/pwsh/profile.ps1" -OutFile $PROFILE

    foreach ($mod in @("dotnet.ps1", "git.ps1", "system.ps1")) {
        Invoke-WebRequest "$RepoBase/pwsh/modules/$mod" -OutFile (Join-Path $ModulesDir $mod)
    }

    # Fastfetch config
    Invoke-WebRequest "$RepoBase/.config/fastfetch/config.jsonc" -OutFile (Join-Path $fastfetchTarget "config.jsonc")

    # Git configs
    foreach ($gitFile in @("config", ".howest", ".personal")) {
        Invoke-WebRequest "$RepoBase/.config/git/$gitFile" -OutFile (Join-Path $gitTarget $gitFile)
    }

    # Windows Terminal settings & HLSL shader
    if ($WtTargetDir) {
        if (Test-Path "$WtTargetDir\settings.json") {
            Copy-Item "$WtTargetDir\settings.json" "$WtTargetDir\settings.json.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')" -Force
        }
        Invoke-WebRequest "$RepoBase/.config/terminal/Win.Terminal.Settings.json" -OutFile "$WtTargetDir\settings.json"
        
        New-Item -ItemType Directory -Force -Path "$WtTargetDir\shaders" | Out-Null
        Invoke-WebRequest "$RepoBase/.config/.poshthemes/shaders/irithyll_snow.hlsl" -OutFile "$WtTargetDir\shaders\irithyll_snow.hlsl"
    }
}

#endregion

Write-Host "`nSetup complete! Run '. PROFILE' to reload." -ForegroundColor Green
