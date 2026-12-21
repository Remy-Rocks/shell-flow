@echo off
rem Entry point for a fresh account: needs no PowerShell 7 and no execution policy change
setlocal

where winget >nul 2>&1 || (
    echo winget is not available yet. Update "App Installer" in the Microsoft Store, sign out and in, then retry.
    pause
    exit /b 1
)

where pwsh >nul 2>&1
if errorlevel 1 (
    echo PowerShell 7 not found. Installing via winget...
    winget install --id Microsoft.PowerShell -e --source winget --accept-source-agreements --accept-package-agreements
)

set "PWSH=pwsh"
where pwsh >nul 2>&1
if errorlevel 1 (
    if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" (
        set "PWSH=%ProgramFiles%\PowerShell\7\pwsh.exe"
    ) else if exist "%LocalAppData%\Microsoft\WindowsApps\pwsh.exe" (
        set "PWSH=%LocalAppData%\Microsoft\WindowsApps\pwsh.exe"
    ) else (
        echo Could not locate pwsh.exe after installation. Open a new terminal or restart, then run setup.cmd again.
        pause
        exit /b 1
    )
)

"%PWSH%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
set "CODE=%errorlevel%"
if %CODE% equ 0 pause
exit /b %CODE%