@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0NFSMW2005NexusVR-core.ps1" %*
exit /b %ERRORLEVEL%
