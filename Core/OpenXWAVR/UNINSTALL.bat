@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0OpenXWAVR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
