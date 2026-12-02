@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0TimeCrisis2VR-core.ps1" %*
exit /b %ERRORLEVEL%
