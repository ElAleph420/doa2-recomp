@echo off
setlocal
rem Evita mezclar los modulos de PowerShell 7 con los de Windows PowerShell
set PSModulePath=
rem En algunos equipos faltan estas carpetas de Windows en el PATH
set "PATH=%SystemRoot%\System32;%SystemRoot%;%SystemRoot%\System32\Wbem;%SystemRoot%\System32\WindowsPowerShell\v1.0;%PATH%"
cd /d "%~dp0"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\windows\compilar.ps1" %*
set CODIGO=%ERRORLEVEL%
if not defined CI pause
exit /b %CODIGO%
