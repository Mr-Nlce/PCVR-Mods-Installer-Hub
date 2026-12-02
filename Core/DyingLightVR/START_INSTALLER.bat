@echo off
setlocal
title Dying Light VR Installer
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0DyingLightVR-core.ps1"
exit /b %ERRORLEVEL%
