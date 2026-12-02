@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0GT2PCVRCurrent-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
