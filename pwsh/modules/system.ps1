# System Utilities & Self-Updater (shellup)

if (-not (Get-Command Get-ShellFlowPaths -ErrorAction SilentlyContinue)) {
    $sfLib = Join-Path (Split-Path $PSScriptRoot -Parent) 'lib/common.ps1'
    if (-not (Test-Path -LiteralPath $sfLib)) {
        $sfLib = [System.IO.Path]::Combine($HOME, '.config', 'shell-flow', 'lib', 'common.ps1')
    }
    if (Test-Path -LiteralPath $sfLib) { . $sfLib }
}

# Check which process is blocking a local port
function port {
    param(
        [Parameter(Mandatory)]
        [int]$p
    )

    if (-not (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue)) {
        Write-Warning 'port is only available where Get-NetTCPConnection is supported.'
        return
    }

    $conn = Get-NetTCPConnection -LocalPort $p -ErrorAction SilentlyContinue
    if ($conn) {
        $conn | Select-Object LocalPort, State, @{
            Name       = 'Process'
            Expression = {
                $proc = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
                if ($proc) { $proc.ProcessName } else { "pid:$($_.OwningProcess)" }
            }
        }
    }
    else {
        Write-Host "Port $p is free." -ForegroundColor Green
    }
}

# Pull latest manifest, profile, helpers, theme, modules, and schemas from GitHub
function shellup {
    $defaults = Get-ShellFlowPaths
    $baseUrl = if ($RepoBase) { $RepoBase.TrimEnd('/') } else { 'https://raw.githubusercontent.com/Remy-Rocks/shell-flow/main' }
    $resolvedConfigDir = if ($ShellFlowDir) { $ShellFlowDir } elseif ($ModulesDir) { Split-Path $ModulesDir -Parent } else { $defaults.ConfigDir }
    $resolvedConfigPath = if ($ConfigPath) { $ConfigPath } else { Join-Path $resolvedConfigDir 'config.json' }
    $resolvedPaths = [pscustomobject]@{
        ConfigDir    = $resolvedConfigDir
        ConfigPath   = $resolvedConfigPath
        ModulesDir   = if ($ModulesDir) { $ModulesDir } else { $defaults.ModulesDir }
        ThemeDir     = if ($ThemeFolder) { $ThemeFolder } else { $defaults.ThemeDir }
        ThemePath    = if ($ThemePath) { $ThemePath } else { $defaults.ThemePath }
        FastfetchDir = $defaults.FastfetchDir
        ProfilePath  = if ($PROFILE) { $PROFILE } else { $defaults.ProfilePath }
    }

    Write-Host "Downloading updates from $baseUrl..." -ForegroundColor Cyan

    $tempDir = Join-Path (Get-ShellFlowTempRoot) "shell-flow-update-$([Guid]::NewGuid())"

    try {
        New-Item -ItemType Directory -Force -Path $tempDir -ErrorAction Stop | Out-Null

        # Step 1: Download and validate manifest.json
        $manifestTemp = Join-Path $tempDir 'manifest.json'
        Invoke-WebRequest -Uri "$baseUrl/manifest.json" -OutFile $manifestTemp -TimeoutSec 15 -ErrorAction Stop
        $manifest = Read-ShellFlowManifest -Path $manifestTemp

        # Step 2: Download all listed files to temp and syntax-check them
        $txItems = [System.Collections.Generic.List[object]]::new()
        $seenDests = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

        for ($i = 0; $i -lt $manifest.files.Count; $i++) {
            $entry = $manifest.files[$i]
            $dest = Resolve-ShellFlowManifestDest -Spec $entry.dest -Paths $resolvedPaths
            if (-not $seenDests.Add($dest)) {
                throw "Manifest resolves to duplicate destination: '$dest'."
            }

            $ext = [System.IO.Path]::GetExtension($entry.src)
            $tempFile = Join-Path $tempDir "file-$i$ext"
            Invoke-WebRequest -Uri "$baseUrl/$($entry.src)" -OutFile $tempFile -TimeoutSec 15 -ErrorAction Stop
            Test-ShellFlowFileSyntax -Path $tempFile

            $txItems.Add([pscustomobject]@{
                    Source  = $tempFile
                    Dest    = $dest
                    Backup  = [bool]$entry.backup
                    Unblock = $true
                })
        }

        # Step 3: Transactionally create missing parent dirs, back up, and deploy all files
        $backups = Copy-ShellFlowFilesTransactional -Items $txItems.ToArray()
        foreach ($bak in $backups) {
            Write-Host "Backup saved to: $bak" -ForegroundColor DarkGray
        }

        # Step 4: Keep local config.json version in sync without clobbering user features/sourceUrl
        if (Test-Path -LiteralPath $resolvedPaths.ConfigPath -PathType Leaf) {
            try {
                $cfg = Get-Content -LiteralPath $resolvedPaths.ConfigPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
                $cfg.version = $manifest.version
                Set-ShellFlowFileAtomic -Path $resolvedPaths.ConfigPath -Content ($cfg | ConvertTo-Json -Depth 5)
            }
            catch {
                Write-Warning "Files updated, but could not bump version in config.json: $($_.Exception.Message)"
            }
        }

        Write-Host "Update complete (v$($manifest.version))! Restart your terminal to apply changes." -ForegroundColor Green
    }
    catch {
        Write-Host "Update aborted: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host 'Your existing files remain unchanged.' -ForegroundColor Yellow
    }
    finally {
        if (Test-Path -LiteralPath $tempDir) {
            Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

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