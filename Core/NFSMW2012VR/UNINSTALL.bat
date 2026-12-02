@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0NFSMW2012VR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
