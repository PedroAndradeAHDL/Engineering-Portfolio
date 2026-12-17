@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist RESULTADOS mkdir RESULTADOS
python scripts\run_quartus.py
exit /b %ERRORLEVEL%
