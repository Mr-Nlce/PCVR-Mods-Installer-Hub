@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0FearPerseusMandateVR-core.ps1" %*
exit /b %errorlevel%
