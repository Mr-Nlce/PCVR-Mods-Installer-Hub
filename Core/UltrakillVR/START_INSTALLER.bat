@echo off
title ULTRAKILL VR Installer
color 0B
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0UltrakillVR-core.ps1"
exit /b %ERRORLEVEL%
