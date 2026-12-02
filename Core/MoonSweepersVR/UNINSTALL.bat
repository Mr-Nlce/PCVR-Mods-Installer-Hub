@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0MoonSweepersVR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
