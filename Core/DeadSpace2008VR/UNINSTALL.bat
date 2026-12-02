@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0DeadSpace2008VR-core.ps1" -Uninstall %*
exit /b %errorlevel%
