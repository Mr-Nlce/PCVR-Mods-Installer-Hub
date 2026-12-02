@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0TimeCrisisVR-core.ps1" %*
exit /b %ERRORLEVEL%
