@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Persona5RoyalVR-core.ps1" %*
exit /b %ERRORLEVEL%
