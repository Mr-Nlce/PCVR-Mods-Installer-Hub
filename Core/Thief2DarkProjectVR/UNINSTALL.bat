@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Thief2DarkProjectVR-core.ps1" -Uninstall %*
exit /b %errorlevel%
