@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0PCVR-Ultrakill\Remove-UltrakillCurrent.ps1" %*
