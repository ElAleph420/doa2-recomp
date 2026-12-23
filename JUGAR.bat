@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\windows\jugar.ps1" %*
set CODIGO=%ERRORLEVEL%
if not defined CI pause
exit /b %CODIGO%
