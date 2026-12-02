@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0LibertyCityVR-core.ps1" -Uninstall %*
exit /b %errorlevel%
