@echo off
cd /d "%~dp0"
python scripts\run_modelsim.py --controls-only
set RC=%ERRORLEVEL%
pause
exit /b %RC%
