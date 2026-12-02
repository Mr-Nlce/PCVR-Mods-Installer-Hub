@echo off
title Heretic VR Installer
color 0B
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0HereticVR-core.ps1" %*
exit /b %ERRORLEVEL%
