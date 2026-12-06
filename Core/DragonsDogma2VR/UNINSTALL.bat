@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0DragonsDogma2VR-core.ps1" -Uninstall %*
exit /b %errorlevel%
