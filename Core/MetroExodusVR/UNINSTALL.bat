@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0MetroExodusVR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
