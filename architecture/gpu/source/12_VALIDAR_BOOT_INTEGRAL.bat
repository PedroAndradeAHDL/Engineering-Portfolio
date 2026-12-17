@echo off
setlocal EnableExtensions
cd /d "%~dp0"
python -u scripts\run_modelsim.py --boot-full-only
set "RC=%ERRORLEVEL%"
echo [GPU] Teste de boot integral isolado. Nao substitui a regressao padrao.
pause
exit /b %RC%
