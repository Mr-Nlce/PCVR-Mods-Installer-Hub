@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0MGS4PCVR-core.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
