@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist RESULTADOS mkdir RESULTADOS
python scripts\run_modelsim.py --raster-only
set "RC=%ERRORLEVEL%"
echo Codigo de retorno: %RC%
echo Este subconjunto nao substitui 05_EXECUTAR_TUDO.bat.
pause
exit /b %RC%
