@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0TheEvilWithin2VR-core.ps1" -Uninstall %*
exit /b %errorlevel%
