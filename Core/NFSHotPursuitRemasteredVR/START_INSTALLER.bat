@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0NFSHotPursuitRemasteredVR-core.ps1" %*
exit /b %ERRORLEVEL%
