@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0BF2142VR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
