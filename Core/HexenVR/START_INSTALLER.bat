@echo off
title Hexen VR Installer
color 0B
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0HexenVR-core.ps1" %*
exit /b %ERRORLEVEL%
