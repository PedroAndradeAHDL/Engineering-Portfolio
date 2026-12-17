@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist RESULTADOS mkdir RESULTADOS
>"RESULTADOS\AUDITORIA_STATUS.txt" echo PENDENTE
python scripts\audit_structure.py >"RESULTADOS\structure_audit.log" 2>&1
if errorlevel 1 goto :falha
python scripts\audit_benchmark.py >"RESULTADOS\benchmark_audit.log" 2>&1
if errorlevel 1 goto :falha
type "RESULTADOS\structure_audit.log"
type "RESULTADOS\benchmark_audit.log"
>"RESULTADOS\AUDITORIA_STATUS.txt" echo PASS
exit /b 0
:falha
if exist "RESULTADOS\structure_audit.log" type "RESULTADOS\structure_audit.log"
if exist "RESULTADOS\benchmark_audit.log" type "RESULTADOS\benchmark_audit.log"
>"RESULTADOS\AUDITORIA_STATUS.txt" echo FALHA
exit /b 1
