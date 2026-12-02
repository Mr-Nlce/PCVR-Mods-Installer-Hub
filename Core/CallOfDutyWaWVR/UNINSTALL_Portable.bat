@echo off
setlocal
call "%~dp0..\WorldWarVRPortable\UNINSTALL.bat" %*
exit /b %ERRORLEVEL%
