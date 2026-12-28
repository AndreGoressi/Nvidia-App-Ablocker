@echo off
setlocal

set "SCRIPT=%~dp0NvidiaAppAdBlocker.ps1"

if not exist "%SCRIPT%" (
    echo [ERROR] NvidiaAppAdBlocker.ps1 not found in: %~dp0
    pause
    exit /b 1
)

pwsh.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
exit /b %ERRORLEVEL%