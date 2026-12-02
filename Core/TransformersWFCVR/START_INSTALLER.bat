@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0TransformersWFCVR-core.ps1" %*
exit /b %errorlevel%
