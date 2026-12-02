@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install_FlatOut2VR.ps1" -Uninstall %*
exit /b %ERRORLEVEL%
