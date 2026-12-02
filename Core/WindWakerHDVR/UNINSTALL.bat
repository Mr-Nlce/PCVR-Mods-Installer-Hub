@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0WindWakerHDVR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
