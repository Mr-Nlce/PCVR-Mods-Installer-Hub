@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0NFSMW2005ImmersionVR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
