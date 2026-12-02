@echo off
title Doom VR Installer
color 0B
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0DoomVR-core.ps1" %*
exit /b %ERRORLEVEL%
