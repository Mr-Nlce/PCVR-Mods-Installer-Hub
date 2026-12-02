@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0FearExtractionPointVR-core.ps1" -Uninstall %*
exit /b %errorlevel%
