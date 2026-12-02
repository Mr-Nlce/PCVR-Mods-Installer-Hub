@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Borderlands3TrilexVR-core.ps1" -Uninstall %*
exit /b %errorlevel%
