# Check which process is blocking a local port
function port {
    param([int]$p)
    Get-NetTCPConnection -LocalPort $p -ErrorAction SilentlyContinue | 
    Select-Object LocalPort, State, @{Name = "Process"; Expression = { (Get-Process -Id $_.OwningProcess).ProcessName } }
}

# Pull latest theme, profile, and modules from GitHub
function shellup {
    Write-Host "Updating shell-flow from $RepoBase..." -ForegroundColor Cyan
    
    New-Item -ItemType Directory -Force -Path $ThemeFolder, $ModulesDir | Out-Null
    
    Invoke-WebRequest "$RepoBase/.config/.poshthemes/$ThemeFile" -OutFile $ThemePath
    Invoke-WebRequest "$RepoBase/pwsh/profile.ps1" -OutFile $PROFILE
    
    foreach ($mod in @("dotnet.ps1", "git.ps1", "system.ps1")) {
        Invoke-WebRequest "$RepoBase/pwsh/modules/$mod" -OutFile (Join-Path $ModulesDir $mod)
    }

    Write-Host "Updated! Herstart je terminal (of run '. `$PROFILE')." -ForegroundColor Green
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
