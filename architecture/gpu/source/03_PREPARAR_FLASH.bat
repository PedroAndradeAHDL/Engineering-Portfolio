@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist "RESULTADOS" mkdir "RESULTADOS"
python "scripts\prepare_programming.py" >"RESULTADOS\preparar_flash.log" 2>&1
set "R=%ERRORLEVEL%"
type "RESULTADOS\preparar_flash.log"
if not "%R%"=="0" (
 echo [BLOQUEADO] Execute auditoria, ModelSim e Quartus+STA antes.
 exit /b %R%
)
exit /b 0
