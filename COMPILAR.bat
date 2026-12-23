@echo off
setlocal
rem Evita mezclar los modulos de PowerShell 7 con los de Windows PowerShell
set PSModulePath=
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\windows\compilar.ps1" %*
set CODIGO=%ERRORLEVEL%
if not defined CI pause
exit /b %CODIGO%
