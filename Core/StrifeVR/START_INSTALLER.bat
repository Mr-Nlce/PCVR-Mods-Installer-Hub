@echo off
title Strife VR Installer
color 0B
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0StrifeVR-core.ps1" %*
exit /b %ERRORLEVEL%
