@echo off
setlocal EnableExtensions
cd /d "%~dp0"
call "%~dp000_AUDITAR_PACOTE.bat"
if errorlevel 1 goto :falha
python "scripts\run_modelsim.py" --animation-only >"RESULTADOS\sim_animation_stdout.txt" 2>&1
if errorlevel 1 goto :falha
type "RESULTADOS\sim_animation_stdout.txt"
echo [PASS] Animacao isolada; regressao completa ainda necessaria.
pause
exit /b 0
:falha
if exist "RESULTADOS\sim_animation_stdout.txt" type "RESULTADOS\sim_animation_stdout.txt"
echo [FALHA] Consulte RESULTADOS.
pause
exit /b 1
