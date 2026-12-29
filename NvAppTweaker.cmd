@echo off
setlocal

set "SCRIPT=%~dp0NvAppTweaker.ps1"

if not exist "%SCRIPT%" (
    echo [ERROR] NvAppTweaker.ps1 not found in: %~dp0
    pause
    exit /b 1
)

pwsh.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
exit /b %ERRORLEVEL%