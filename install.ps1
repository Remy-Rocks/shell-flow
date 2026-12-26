# install.ps1 - Customizable Terminal Bootstrapper
[CmdletBinding(DefaultParameterSetName = 'Interactive')]
param(
    [Parameter(ParameterSetName = 'Full')][switch]$Full,
    [Parameter(ParameterSetName = 'Minimal')][switch]$Minimal,
    [Parameter(ParameterSetName = 'Custom')][switch]$Custom,
    [Parameter(ParameterSetName = 'Preset')][string]$Preset
)

if ($PSVersionTable.PSVersion -lt [version]'7.2') {
    $pwsh = Get-Command pwsh -ErrorAction SilentlyContinue
    if ($pwsh -and $PSCommandPath) {
        # Rebuild arguments manually so spaces and switches survive forwarding from PS 5.1
        $forward = @(foreach ($key in $PSBoundParameters.Keys) {
                "-$key"
                if ($PSBoundParameters[$key] -isnot [switch]) { [string]$PSBoundParameters[$key] }
            })
        & $pwsh.Source -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @forward
        exit $LASTEXITCODE
    }
    Write-Host "PowerShell 7.2+ is required. Run 'winget install Microsoft.PowerShell' and try again in pwsh." -ForegroundColor Yellow
    return
}
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "winget not found. Install 'App Installer' from the Microsoft Store." -ForegroundColor Yellow
    return
}

$ErrorActionPreference = 'Stop'

#region Configuration

$Repo = 'Remy-Rocks/shell-flow'
$Branch = 'main'
$RepoBase = "https://raw.githubusercontent.com/$Repo/$Branch"

#endregion

#region Helpers

function Read-YesNo {
    param([string]$Question)
    $answer = Read-Host "$Question [Y/n]"
    return ($answer -eq '' -or $answer -match '^[yY]')
}

# Reads a preset file and rejects anything that does not match contracts/preset.schema.json
function Read-ShellFlowPreset {
    param([string]$Path, [string]$SchemaPath)

    $preset = Read-ShellFlowValidatedJson -Path $Path -SchemaPath $SchemaPath -Label 'Preset'

    # Checks the schema cannot express, or that must hold even if the schema changes:
    # the id ends up on a winget command line.
    foreach ($tool in $preset.tools) {
        if ($tool.provider -ne 'winget') { throw "Unsupported provider '$($tool.provider)' for $($tool.id)." }
        if ($tool.id -notmatch '^[A-Za-z0-9][A-Za-z0-9_+\-]*(\.[A-Za-z0-9_+\-]+)+$') { throw "Invalid package id: $($tool.id)" }
    }
    $duplicates = @($preset.tools | Group-Object { $_.id.ToLowerInvariant() } | Where-Object Count -gt 1)
    if ($duplicates) { throw "Duplicate tool id: $($duplicates.Name -join ', ')" }

    $preset
}

# Translates a preset into the same shapes the interactive modes produce
function ConvertTo-InstallPlan {
    param($Preset)

    $features = $Preset.features
    [pscustomobject]@{
        Packages = @($Preset.tools | ForEach-Object { @{ Id = $_.id; Name = $_.id; Required = ($_.required -ne $false) } })
        Options  = @{
            Font       = ($features.nerdFont -eq $true)
            Enrichment = ($features.enrichment -eq $true)
            Terminal   = ($features.terminalSettings -eq $true)
            GitConfig  = ($features.gitConfig -eq $true)
        }
    }
}

function Add-MissingPathEntries {
    $current = @($env:Path -split [System.IO.Path]::PathSeparator | Where-Object { $_ })
    $fresh = @(
        ([Environment]::GetEnvironmentVariable('Path', 'Machine') -split [System.IO.Path]::PathSeparator)
        ([Environment]::GetEnvironmentVariable('Path', 'User') -split [System.IO.Path]::PathSeparator)
    ) | Where-Object { $_ }

    $comparison = if ($IsWindows) { [System.StringComparer]::OrdinalIgnoreCase } else { [System.StringComparer]::Ordinal }
    $seen = [System.Collections.Generic.HashSet[string]]::new($comparison)
    foreach ($p in $current) { [void]$seen.Add($p) }

    foreach ($p in $fresh) {
        if ($seen.Add($p)) { $current += $p }
    }
    $env:Path = $current -join [System.IO.Path]::PathSeparator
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
    Font       = 'Install CaskaydiaCove Nerd Font?'
    Enrichment = 'Enable Enrichment (fastfetch startup & bonfire command)?'
    Terminal   = 'Install Windows Terminal settings?'
    GitConfig  = 'Install Git configuration?'
}

$toInstall = @()
$options = @{}

if (-not $Preset) {
    if (-not ($Full -or $Minimal -or $Custom)) {
        Write-Host "`nChoose installation mode:" -ForegroundColor Cyan
        Write-Host '  [1] Full Basekit (Recommended - all tools + configs + enrichment)'
        Write-Host '  [2] Minimal (Core CLI tools only)'
        Write-Host '  [3] Custom (Pick packages, configs & enrichment manually)'
        switch (Read-Host 'Selection [1/2/3] (Default: 1)') {
            '2' { $Minimal = $true }
            '3' { $Custom = $true }
            default { $Full = $true }
        }
    }

    $toInstall = @($packages | Where-Object {
            if ($Custom) { Read-YesNo "Install $($_.Name)?" } else { $Full -or $_.Core }
        })

    foreach ($key in $prompts.Keys) {
        $options[$key] = if ($Custom) { Read-YesNo $prompts[$key] } else { [bool]$Full }
    }
}

#endregion

#region Source, Validation & Deploy

$tempDir = $null
$source = $PSScriptRoot

try {
    if (-not $source -or -not (Test-Path -LiteralPath (Join-Path $source 'manifest.json'))) {
        Write-Host "Downloading $Repo from GitHub..." -ForegroundColor Cyan
        $tempRoot = if ($env:TEMP) { $env:TEMP } else { [System.IO.Path]::GetTempPath() }
        $tempDir = Join-Path $tempRoot "shell-flow-$([Guid]::NewGuid())"
        New-Item -ItemType Directory -Force -Path $tempDir -ErrorAction Stop | Out-Null
        Invoke-WebRequest "https://github.com/$Repo/archive/refs/heads/$Branch.zip" -OutFile (Join-Path $tempDir 'repo.zip') -TimeoutSec 30 -ErrorAction Stop
        Expand-Archive -LiteralPath (Join-Path $tempDir 'repo.zip') -DestinationPath (Join-Path $tempDir 'repo') -Force -ErrorAction Stop
        $source = (Get-ChildItem -LiteralPath (Join-Path $tempDir 'repo') -Directory | Select-Object -First 1).FullName
    }

    # Load shared helpers once source is available
    . (Join-Path (Join-Path $source 'pwsh') 'lib/common.ps1')
    $paths = Get-ShellFlowPaths
    $manifest = Read-ShellFlowManifest -Path (Join-Path $source 'manifest.json')

    # Fail fast if any manifest file is missing before installing packages
    $txItems = [System.Collections.Generic.List[object]]::new()
    foreach ($entry in $manifest.files) {
        $srcPath = Resolve-ShellFlowSafeChildPath -RootPath $source -RelativePath $entry.src
        if (-not (Test-Path -LiteralPath $srcPath -PathType Leaf)) {
            throw "Manifest source file not found: '$($entry.src)'."
        }
        $destPath = Resolve-ShellFlowManifestDest -Spec $entry.dest -Paths $paths
        $txItems.Add([pscustomobject]@{
                Source  = $srcPath
                Dest    = $destPath
                Backup  = [bool]$entry.backup
                Unblock = $true
            })
    }

    # A preset replaces the choices made above and is validated before anything is installed
    if ($Preset) {
        $presetSchema = Join-Path (Join-Path $source 'contracts') 'preset.schema.json'
        $presetData = Read-ShellFlowPreset -Path $Preset -SchemaPath $presetSchema
        $plan = ConvertTo-InstallPlan $presetData
        $toInstall = $plan.Packages
        $options = $plan.Options
        Write-Host "Applying preset '$($presetData.name)' ($($toInstall.Count) tools)..." -ForegroundColor Cyan
    }

    #region Packages

    foreach ($pkg in $toInstall) {
        Write-Host "Installing $($pkg.Name)..." -ForegroundColor Cyan
        winget install --id $pkg.Id -e --silent --accept-source-agreements --accept-package-agreements
        # Non-zero also means "already installed, no upgrade", so warn and continue
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "winget returned exit code $LASTEXITCODE for $($pkg.Name)."
        }
    }

    Add-MissingPathEntries

    if ($options.Font -and (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
        Write-Host 'Installing CaskaydiaCove NF...' -ForegroundColor Cyan
        oh-my-posh font install CascadiaCode
    }

    if ((Get-Command fzf -ErrorAction SilentlyContinue) -and -not (Get-Module -ListAvailable -Name PSFzf)) {
        Write-Host 'Installing PSFzf PowerShell module...' -ForegroundColor Cyan
        Install-Module -Name PSFzf -Repository PSGallery -Scope CurrentUser -Force
    }

    #endregion

    #region Deploy

    Write-Host 'Deploying files...' -ForegroundColor Cyan

    # Fastfetch: whole folder including logos, backup config.jsonc only
    $ffSource = Join-Path (Join-Path $source 'config') 'fastfetch'
    if ($toInstall.Id -contains 'Fastfetch-cli.Fastfetch' -and (Test-Path -LiteralPath $ffSource -PathType Container)) {
        foreach ($file in Get-ChildItem -LiteralPath $ffSource -File -Recurse) {
            if ($file.LinkType) { continue }
            $rel = [System.IO.Path]::GetRelativePath($ffSource, $file.FullName).Replace('\', '/')
            $txItems.Add([pscustomobject]@{
                    Source  = $file.FullName
                    Dest    = Resolve-ShellFlowSafeChildPath -RootPath $paths.FastfetchDir -RelativePath $rel
                    Backup  = ($rel -ieq 'config.jsonc')
                    Unblock = $true
                })
        }
    }

    # Git config: linked through include.path so existing global config stays intact
    $gitSource = Join-Path (Join-Path (Join-Path $source 'config') 'git') 'config'
    $installGitConfig = $options.GitConfig -and (Test-Path -LiteralPath $gitSource -PathType Leaf) -and (Get-Command git -ErrorAction SilentlyContinue)
    if ($installGitConfig) {
        $txItems.Add([pscustomobject]@{
                Source  = $gitSource
                Dest    = Join-Path $paths.GitDir 'config'
                Backup  = $false
                Unblock = $true
            })
    }

    # Windows Terminal settings & shader: deploy shader only when Terminal and settings exist
    if ($options.Terminal) {
        $terminals = @(Get-Item (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal*') -ErrorAction SilentlyContinue)
        $settingsSource = Join-Path (Join-Path (Join-Path $source 'config') 'terminal') 'Win.Terminal.Settings.json'
        $shaderSource = [System.IO.Path]::Combine($source, 'config', '.poshthemes', 'shaders', 'irithyll_snow.hlsl')

        if (-not $terminals) {
            Write-Host 'Windows Terminal not found, settings skipped.' -ForegroundColor Yellow
        }
        elseif (Test-Path -LiteralPath $settingsSource -PathType Leaf) {
            if (Test-Path -LiteralPath $shaderSource -PathType Leaf) {
                $txItems.Add([pscustomobject]@{
                        Source  = $shaderSource
                        Dest    = Join-Path $paths.ShadersDir 'irithyll_snow.hlsl'
                        Backup  = $false
                        Unblock = $true
                    })
            }
            foreach ($terminal in $terminals) {
                $txItems.Add([pscustomobject]@{
                        Source  = $settingsSource
                        Dest    = Join-Path (Join-Path $terminal.FullName 'LocalState') 'settings.json'
                        Backup  = $true
                        Unblock = $true
                    })
            }
        }
    }

    $backups = Copy-ShellFlowFilesTransactional -Items $txItems.ToArray()
    foreach ($bak in $backups) {
        Write-Host "Backup saved > $bak" -ForegroundColor DarkGray
    }

    if ($installGitConfig) {
        $include = (Join-Path $paths.GitDir 'config').Replace('\', '/')
        if ((git config --global --get-all include.path) -notcontains $include) {
            git config --global --add include.path $include
        }

        # Check global scope explicitly so a local repo config cannot silence the prompt
        foreach ($key in 'user.name', 'user.email') {
            if (-not (git config --global --get $key)) {
                $value = Read-Host "Git $key (empty = skip)"
                if ($value) { git config --global $key $value }
            }
        }
    }

    # Write config.json last and atomically so version/features only advance after full deploy
    $configContent = [ordered]@{
        '$schema' = "$RepoBase/schema.json"
        version   = $manifest.version
        sourceUrl = $RepoBase
        features  = @{ enrichment = [bool]$options.Enrichment }
    } | ConvertTo-Json -Depth 3
    Set-ShellFlowFileAtomic -Path $paths.ConfigPath -Content $configContent

    #endregion
}
finally {
    if ($tempDir -and (Test-Path -LiteralPath $tempDir)) {
        Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "`nSetup complete! Open a new Windows Terminal tab (or run '. `$PROFILE') to activate everything." -ForegroundColor Green