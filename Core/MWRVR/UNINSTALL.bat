@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0MWRVR-core.ps1" -Uninstall %*
exit /b %errorlevel%
