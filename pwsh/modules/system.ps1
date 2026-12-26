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

    $tempDir = Join-Path ([System.IO.Path]::GetTempPath()) "shell-flow-update-$([Guid]::NewGuid())"
    $rollbackDir = Join-Path $tempDir 'rollback'
    $backedUp = [System.Collections.Generic.List[hashtable]]::new()
    $createdNew = [System.Collections.Generic.List[string]]::new()
    $copyStarted = $false

    try {
        New-Item -ItemType Directory -Force -Path $tempDir, $rollbackDir -ErrorAction Stop | Out-Null

        $downloads = @(
            @{ Url = "$RepoBase/config/.poshthemes/$ThemeFile"; Dest = $ThemePath; Temp = "$tempDir\$ThemeFile" },
            @{ Url = "$RepoBase/pwsh/profile.ps1"; Dest = $PROFILE; Temp = "$tempDir\profile.ps1" },
            @{ Url = "$RepoBase/pwsh/modules/dotnet.ps1"; Dest = "$ModulesDir\dotnet.ps1"; Temp = "$tempDir\dotnet.ps1" },
            @{ Url = "$RepoBase/pwsh/modules/git.ps1"; Dest = "$ModulesDir\git.ps1"; Temp = "$tempDir\git.ps1" },
            @{ Url = "$RepoBase/pwsh/modules/system.ps1"; Dest = "$ModulesDir\system.ps1"; Temp = "$tempDir\system.ps1" },
            @{ Url = "$RepoBase/pwsh/modules/templates.ps1"; Dest = "$ModulesDir\templates.ps1"; Temp = "$tempDir\templates.ps1" },
            @{ Url = "$RepoBase/contracts/template.schema.json"; Dest = "$ShellFlowDir\contracts\template.schema.json"; Temp = "$tempDir\template.schema.json" }
        )

        # Step 1: Download all files to temp first
        foreach ($item in $downloads) {
            Invoke-WebRequest -Uri $item.Url -OutFile $item.Temp -ErrorAction Stop
        }

        # Step 2: Ensure all unique parent folders exist before modifying any file
        $targetDirs = @($downloads | ForEach-Object { Split-Path -Path $_.Dest -Parent } | Select-Object -Unique)
        foreach ($dir in $targetDirs) {
            New-Item -ItemType Directory -Force -Path $dir -ErrorAction Stop | Out-Null
        }

        # Step 3: Save a permanent profile backup and temp rollback snapshots for all targets
        if (Test-Path -LiteralPath $PROFILE) {
            $backupPath = "$PROFILE.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
            Copy-Item -LiteralPath $PROFILE -Destination $backupPath -Force -ErrorAction Stop
            Write-Host "Backup of current profile saved to: $backupPath" -ForegroundColor DarkGray
        }

        for ($i = 0; $i -lt $downloads.Count; $i++) {
            $dest = $downloads[$i].Dest
            if (Test-Path -LiteralPath $dest) {
                $snap = Join-Path $rollbackDir "$i.bak"
                Copy-Item -LiteralPath $dest -Destination $snap -Force -ErrorAction Stop
                $backedUp.Add(@{ Dest = $dest; Snap = $snap })
            }
            else {
                $createdNew.Add($dest)
            }
        }

        # Step 4: Copy all downloaded files into place
        $copyStarted = $true
        foreach ($item in $downloads) {
            Copy-Item -LiteralPath $item.Temp -Destination $item.Dest -Force -ErrorAction Stop
        }

        Write-Host "Update complete! Restart your terminal to apply changes." -ForegroundColor Green
    }
    catch {
        Write-Host "Update aborted: $($_.Exception.Message)" -ForegroundColor Red
        if ($copyStarted) {
            $rollbackFailed = $false
            foreach ($entry in $backedUp) {
                try {
                    Copy-Item -LiteralPath $entry.Snap -Destination $entry.Dest -Force -ErrorAction Stop
                }
                catch {
                    $rollbackFailed = $true
                    Write-Warning "Could not restore '$($entry.Dest)': $($_.Exception.Message)"
                }
            }
            foreach ($newFile in $createdNew) {
                if (Test-Path -LiteralPath $newFile) {
                    Remove-Item -LiteralPath $newFile -Force -ErrorAction SilentlyContinue
                }
            }
            if ($rollbackFailed) {
                Write-Host "Rollback was incomplete; check the warnings above." -ForegroundColor Yellow
            }
            else {
                Write-Host "Rolled back changes; your existing files remain unchanged." -ForegroundColor Yellow
            }
        }
        else {
            Write-Host "Your existing files remain unchanged." -ForegroundColor Yellow
        }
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
