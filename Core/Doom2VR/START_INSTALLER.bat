@echo off
title Doom 2 VR Installer
color 0B
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Doom2VR-core.ps1" %*
exit /b %ERRORLEVEL%
