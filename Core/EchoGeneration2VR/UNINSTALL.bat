@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0EchoGeneration2VR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
