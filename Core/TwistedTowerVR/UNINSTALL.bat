@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0TwistedTowerVR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
