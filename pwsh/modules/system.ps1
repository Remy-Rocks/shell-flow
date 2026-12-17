# Check which process is blocking a local port
function port {
    param([int]$p)

    $conn = Get-NetTCPConnection -LocalPort $p -ErrorAction SilentlyContinue
    if ($conn) {
        $conn | Select-Object LocalPort, State, @{Name = "Process"; Expression = { (Get-Process -Id $_.OwningProcess).ProcessName } }
    }
    else {
        Write-Host "Port $p is free." -ForegroundColor Green
    }
}

# Pull latest theme, profile, and modules from GitHub
function shellup {
    Write-Host "Downloading updates from $RepoBase..." -ForegroundColor Cyan
    
    $tempDir = Join-Path $env:TEMP "shell-flow-update-$(Get-Random)"
    New-Item -ItemType Directory -Force -Path $tempDir | Out-Null

    try {
        $downloads = @(
            @{ Url = "$RepoBase/config/.poshthemes/$ThemeFile"; Dest = $ThemePath; Temp = "$tempDir\$ThemeFile" },
            @{ Url = "$RepoBase/pwsh/profile.ps1"; Dest = $PROFILE; Temp = "$tempDir\profile.ps1" },
            @{ Url = "$RepoBase/pwsh/modules/dotnet.ps1"; Dest = "$ModulesDir\dotnet.ps1"; Temp = "$tempDir\dotnet.ps1" },
            @{ Url = "$RepoBase/pwsh/modules/git.ps1"; Dest = "$ModulesDir\git.ps1"; Temp = "$tempDir\git.ps1" },
            @{ Url = "$RepoBase/pwsh/modules/system.ps1"; Dest = "$ModulesDir\system.ps1"; Temp = "$tempDir\system.ps1" }
        )

        # Step 1: Download all files to temp first with ErrorAction Stop
        foreach ($item in $downloads) {
            Invoke-WebRequest -Uri $item.Url -OutFile $item.Temp -ErrorAction Stop
        }

        # Step 2: Back up the current profile before overwriting
        if (Test-Path $PROFILE) {
            $backupPath = "$PROFILE.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
            Copy-Item -Path $PROFILE -Destination $backupPath -Force
            Write-Host "Backup of current profile saved to: $backupPath" -ForegroundColor DarkGray
        }

        # Step 3: Ensure target folders exist and move new files there
        New-Item -ItemType Directory -Force -Path $ThemeFolder, $ModulesDir, (Split-Path $PROFILE) | Out-Null
        foreach ($item in $downloads) {
            Copy-Item -Path $item.Temp -Destination $item.Dest -Force
        }

        Write-Host "Update complete! Restart your terminal to apply changes." -ForegroundColor Green
    }
    catch {
        Write-Host "Update aborted: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "Your existing files remain unchanged." -ForegroundColor Yellow
    }
    finally {
        if (Test-Path $tempDir) {
            Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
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
