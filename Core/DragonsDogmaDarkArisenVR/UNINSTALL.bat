@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0DragonsDogmaDarkArisenVR-core.ps1" -Uninstall %*
exit /b %errorlevel%
