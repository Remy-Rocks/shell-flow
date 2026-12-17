@echo off
rem Double-click entry point. install.ps1 handles PowerShell 7 itself.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
set "CODE=%errorlevel%"
if "%~1"=="" pause
exit /b %CODE%