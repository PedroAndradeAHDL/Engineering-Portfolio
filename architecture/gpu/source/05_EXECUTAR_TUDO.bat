@echo off
setlocal EnableExtensions
cd /d "%~dp0"
set "RC=0"
echo =========================================================
echo  GPU V5.17.0 BENCHMARK MODE - SW16 - GPU60 / PHY110 / 16 LANES
echo =========================================================
echo [1/5] Auditar estrutura, BIN original e BIN de benchmark
call "%~dp000_AUDITAR_PACOTE.bat"
if errorlevel 1 goto :falha
echo [2/5] Executar 5 testbenches focados em boot, DMA, streaming e controles
call "%~dp001_VALIDAR_MODELSIM.bat" --benchmark
if errorlevel 1 goto :falha
echo [3/5] Compilar GPU e verificar STA fisico + IO packing
call "%~dp002_COMPILAR_QUARTUS.bat"
if errorlevel 1 goto :falha
echo [4/5] Preparar SOF+BIN combinada pareados para programacao manual
call "%~dp003_PREPARAR_FLASH.bat"
if errorlevel 1 goto :falha
echo [5/5] Empacotar resultados
call "%~dp004_EMPACOTAR_RESULTADOS.bat"
if errorlevel 1 goto :falha
echo [PASS] Suite automatizada concluida. Hardware ainda precisa de teste.
goto :fim
:falha
echo [FALHA] Fluxo interrompido. NAO PROGRAME SOF que falhou nas verificacoes.
set "RC=1"
call "%~dp004_EMPACOTAR_RESULTADOS.bat"
:fim
echo.
echo Consulte pasta RESULTADOS. Pressione tecla para fechar.
pause >nul
exit /b %RC%
