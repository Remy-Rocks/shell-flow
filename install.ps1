# install.ps1 - Customizable Terminal Bootstrapper
[CmdletBinding(DefaultParameterSetName = 'Interactive')]
param(
    [Parameter(ParameterSetName = 'Full')][switch]$Full,
    [Parameter(ParameterSetName = 'Minimal')][switch]$Minimal,
    [Parameter(ParameterSetName = 'Custom')][switch]$Custom
)

if ($PSVersionTable.PSVersion -lt [version]'7.2') {
    $pwsh = Get-Command pwsh -ErrorAction SilentlyContinue
    if ($pwsh -and $PSCommandPath) {
        & $pwsh.Source -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @PSBoundParameters
        exit $LASTEXITCODE
    }
    Write-Host "PowerShell 7.2+ is required. Run 'winget install Microsoft.PowerShell' and try again in pwsh." -ForegroundColor Yellow
    return
}
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "winget not found. Install 'App Installer' from the Microsoft Store." -ForegroundColor Yellow
    return
}

$ErrorActionPreference = "Stop"

#region Configuration

$Repo = "Remy-Rocks/shell-flow"
$Branch = "main"
$RepoBase = "https://raw.githubusercontent.com/$Repo/$Branch"

$ThemeFile = "shell-flow.omp.json"
$ThemeTargetPath = "$HOME\.poshthemes\$ThemeFile"
$ConfigDir = "$HOME\.config\shell-flow"
$ModulesDir = "$ConfigDir\modules"
$GitDir = "$ConfigDir\git"
$FastfetchDir = "$HOME\.config\fastfetch"

$VersionNumber = "0.3.0"

#endregion 

#region Helpers

function Backup-File {
    param([string]$Path)
    if (Test-Path $Path) {
        # yyyyMMdd sorts correctly and is valid in file names
        $backupPath = "$Path.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item $Path -Destination $backupPath -Force
        Write-Host "Backup saved > $backupPath" -ForegroundColor DarkGray
    }
}

function Install-File {
    param([string]$Source, [string]$Destination)
    New-Item -ItemType Directory -Force -Path (Split-Path $Destination) | Out-Null
    Copy-Item $Source -Destination $Destination -Force
    # A browser-downloaded zip marks files as "from the internet"
    if ($IsWindows) { Unblock-File $Destination }
}

function Read-YesNo {
    param([string]$Question)
    $answer = Read-Host "$Question [Y/n]"
    return ($answer -eq "" -or $answer -match "^[yY]")
}

#endregion

#region Choices

$packages = @(
    @{ Id = "Git.Git"; Name = "Git"; Core = $true },
    @{ Id = "JanDeDobbeleer.OhMyPosh"; Name = "Oh My Posh (Prompt)"; Core = $true },
    @{ Id = "ajeetdsouza.zoxide"; Name = "zoxide (Smart cd)"; Core = $true },
    @{ Id = "eza-community.eza"; Name = "eza (Modern ls)"; Core = $true },
    @{ Id = "sharkdp.bat"; Name = "bat (Syntax cat)"; Core = $true },
    @{ Id = "junegunn.fzf"; Name = "fzf (Fuzzy Finder)"; Core = $true },
    @{ Id = "Fastfetch-cli.Fastfetch"; Name = "fastfetch (System Info)"; Core = $false }
)

# Full = everything on, Minimal = everything off, Custom = ask per option
$prompts = [ordered]@{
    Font       = "Install CaskaydiaCove Nerd Font?"
    Enrichment = "Enable Enrichment (fastfetch startup & bonfire command)?"
    Terminal   = "Install Windows Terminal settings?"
    GitConfig  = "Install Git configuration?"
}

if (-not ($Full -or $Minimal -or $Custom)) {
    Write-Host "`nChoose installation mode:" -ForegroundColor Cyan
    Write-Host "  [1] Full Basekit (Recommended - all tools + configs + enrichment)"
    Write-Host "  [2] Minimal (Core CLI tools only)"
    Write-Host "  [3] Custom (Pick packages, configs & enrichment manually)"
    switch (Read-Host "Selection [1/2/3] (Default: 1)") {
        "2" { $Minimal = $true }
        "3" { $Custom = $true }
        default { $Full = $true }
    }
}

$toInstall = @($packages | Where-Object {
        if ($Custom) { Read-YesNo "Install $($_.Name)?" } else { $Full -or $_.Core }
    })

$options = @{}
foreach ($key in $prompts.Keys) {
    $options[$key] = if ($Custom) { Read-YesNo $prompts[$key] } else { [bool]$Full }
}

#endregion

#region Source

# Use the local clone, otherwise download the whole repo as a zip
$tempDir = $null
$source = $PSScriptRoot

try {
    if (-not $source -or -not (Test-Path "$source\pwsh\profile.ps1")) {
        Write-Host "Downloading $Repo from GitHub..." -ForegroundColor Cyan
        $tempDir = Join-Path ([IO.Path]::GetTempPath()) "shell-flow-$(Get-Random)"
        New-Item -ItemType Directory -Force -Path $tempDir | Out-Null
        Invoke-WebRequest "https://github.com/$Repo/archive/refs/heads/$Branch.zip" -OutFile "$tempDir\repo.zip"
        Expand-Archive "$tempDir\repo.zip" -DestinationPath "$tempDir\repo"
        $source = (Get-ChildItem "$tempDir\repo" -Directory | Select-Object -First 1).FullName
    }

    #endregion

    #region Packages

    foreach ($pkg in $toInstall) {
        Write-Host "Installing $($pkg.Name)..." -ForegroundColor Cyan
        winget install --id $pkg.Id -e --silent --accept-source-agreements --accept-package-agreements
        # Non-zero also means "already installed, no upgrade", so warn and continue
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "winget returned exit code $LASTEXITCODE for $($pkg.Name)."
        }
    }

    # Right after winget, so oh-my-posh, git and fzf are found below
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

    if ($options.Font -and (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
        Write-Host "Installing CaskaydiaCove NF..." -ForegroundColor Cyan
        oh-my-posh font install CascadiaCode
    }

    if ((Get-Command fzf -ErrorAction SilentlyContinue) -and -not (Get-Module -ListAvailable -Name PSFzf)) {
        Write-Host "Installing PSFzf PowerShell module..." -ForegroundColor Cyan
        Install-Module -Name PSFzf -Repository PSGallery -Scope CurrentUser -Force
    }

    #endregion

    #region Deploy

    Write-Host "Deploying files..." -ForegroundColor Cyan

    New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null
    [ordered]@{
        '$schema' = "$RepoBase/schema.json"
        version   = $VersionNumber
        sourceUrl = $RepoBase
        features  = @{ enrichment = $options.Enrichment }
    } | ConvertTo-Json -Depth 3 | Set-Content "$ConfigDir\config.json" -Encoding UTF8

    # Profile, theme and modules
    Backup-File $PROFILE
    Install-File "$source\pwsh\profile.ps1" $PROFILE
    Install-File "$source\config\.poshthemes\$ThemeFile" $ThemeTargetPath
    foreach ($module in Get-ChildItem "$source\pwsh\modules" -Filter *.ps1) {
        Install-File $module.FullName "$ModulesDir\$($module.Name)"
    }

    # Fastfetch: whole folder, including logos
    if ($toInstall.Id -contains "Fastfetch-cli.Fastfetch" -and (Test-Path "$source\config\fastfetch")) {
        Backup-File "$FastfetchDir\config.jsonc"
        New-Item -ItemType Directory -Force -Path $FastfetchDir | Out-Null
        Copy-Item "$source\config\fastfetch\*" -Destination $FastfetchDir -Recurse -Force
    }

    # Git: own file linked through include.path; existing config is kept
    if ($options.GitConfig -and (Test-Path "$source\config\git\config") -and (Get-Command git -ErrorAction SilentlyContinue)) {
        Install-File "$source\config\git\config" "$GitDir\config"

        $include = "$GitDir\config".Replace("\", "/")
        if ((git config --global --get-all include.path) -notcontains $include) {
            git config --global --add include.path $include
        }

        # Only ask when there is no identity yet
        foreach ($key in "user.name", "user.email") {
            if (-not (git config --get $key)) {
                $value = Read-Host "Git $key (empty = skip)"
                if ($value) { git config --global $key $value }
            }
        }
    }

    # Windows Terminal settings & HLSL shader
    if ($options.Terminal) {
        # Stable and Preview can be installed side by side: update both
        $terminals = @(Get-Item "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal*" -ErrorAction SilentlyContinue)
        $settings = "$source\config\terminal\Win.Terminal.Settings.json"
        $shader = "$source\config\.poshthemes\shaders\irithyll_snow.hlsl" 

        # Fixed location, so settings.json works for every user and Terminal version
        if (Test-Path $shader) { Install-File $shader "$ConfigDir\shaders\irithyll_snow.hlsl" }

        foreach ($terminal in $terminals) {
            $wtDir = Join-Path $terminal.FullName "LocalState"
            if (Test-Path $settings) {
                Backup-File "$wtDir\settings.json"
                Install-File $settings "$wtDir\settings.json"
            }
        }
        if (-not $terminals) {
            Write-Host "Windows Terminal not found, settings skipped." -ForegroundColor Yellow
        }
    }

    #endregion
}
finally {
    if ($tempDir) { Remove-Item $tempDir -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host "`nSetup complete! Open a new Windows Terminal tab (or run '. `$PROFILE') to activate everything." -ForegroundColor Green