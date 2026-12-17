@echo off
setlocal EnableExtensions
cd /d "%~dp0"
python scripts\recompile_seed.py %*
set "RC=%ERRORLEVEL%"
pause
exit /b %RC%
