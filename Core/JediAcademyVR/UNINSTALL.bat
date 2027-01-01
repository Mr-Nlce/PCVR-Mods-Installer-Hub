@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0JediAcademyVR-core.ps1" -Uninstall %*
exit /b %errorlevel%
