@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist "RESULTADOS" mkdir "RESULTADOS"
where python >nul 2>nul
if errorlevel 1 exit /b 2
python "scripts\run_modelsim.py" %* >"RESULTADOS\sim_runner_stdout.txt" 2>&1
set "R=%ERRORLEVEL%"
type "RESULTADOS\sim_runner_stdout.txt"
if not "%R%"=="0" (
 echo [FALHA] ModelSim: consulte RESULTADOS. NAO GRAVAR.
 exit /b %R%
)
exit /b 0
