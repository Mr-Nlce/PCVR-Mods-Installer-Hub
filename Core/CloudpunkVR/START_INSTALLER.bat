@echo off
title Cloudpunk VR Installer
color 0B
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0CloudpunkVR-core.ps1" %*
exit /b %ERRORLEVEL%
