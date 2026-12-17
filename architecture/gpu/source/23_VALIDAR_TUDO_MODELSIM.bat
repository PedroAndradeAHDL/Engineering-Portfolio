@echo off
cd /d "%~dp0"
call "%~dp001_VALIDAR_MODELSIM.bat" all
set "RC=%ERRORLEVEL%"
pause
exit /b %RC%
