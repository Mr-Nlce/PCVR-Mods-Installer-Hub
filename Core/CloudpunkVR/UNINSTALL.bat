@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0CloudpunkVR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
