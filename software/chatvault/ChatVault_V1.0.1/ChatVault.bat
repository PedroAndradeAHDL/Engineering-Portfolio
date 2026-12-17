@echo off
setlocal
cd /d "%~dp0"
set "PYTHONUTF8=1"
set "PYTHONNOUSERSITE=1"
:menu
cls
echo ========================================
echo   CHATVAULT V1.0.1
echo ========================================
if exist .venv\Scripts\python.exe (echo Ambiente virtual encontrado.) else (echo Instale as dependencias na opcao 1.)
echo.
echo  [1] Instalar / reparar ambiente
echo  [2] Configurar extensao Chrome
echo  [3] Exportar uma conversa
echo  [4] Exportar lote de conversas
echo  [5] Abrir biblioteca
echo  [6] Auditar integridade local
echo  [7] Configuracoes da biblioteca
echo  [8] Diagnostico e certificacao
echo  [0] Sair
echo.
choice /c 123456780 /n /m "Opcao: "
if errorlevel 9 exit /b 0
if errorlevel 8 goto diag
if errorlevel 7 goto config
if errorlevel 6 goto audit
if errorlevel 5 goto library
if errorlevel 4 goto batch
if errorlevel 3 goto single
if errorlevel 2 goto extension
if errorlevel 1 goto install
goto menu
:install
if not exist .venv\Scripts\python.exe (
  where py >nul 2>nul
  if errorlevel 1 (python -m venv .venv) else (py -3 -m venv .venv)
)
if not exist .venv\Scripts\python.exe goto fail
.venv\Scripts\python.exe -m pip install -r requirements.txt
if errorlevel 1 goto fail
.venv\Scripts\python.exe -m playwright install chromium
if errorlevel 1 goto fail
echo Ambiente preparado.
goto done
:extension
start "" explorer.exe "%~dp0extensao"
echo Abra chrome://extensions no Chrome habitual.
echo Remova a versao antiga, habilite modo desenvolvedor e carregue a pasta extensao.
echo Atualize a pagina do ChatGPT. Nao altere politicas administrativas.
goto done
:single
call :run single
goto done
:batch
call :run batch
goto done
:library
call :run library
goto done
:audit
call :run audit
goto done
:config
call :run config
goto done
:diag
call :run diagnostics
goto done
:run
if not exist .venv\Scripts\python.exe (echo Execute primeiro a opcao 1.& exit /b 1)
.venv\Scripts\python.exe central.py %1
if errorlevel 1 echo Operacao encerrada com aviso ou erro. Consulte o resultado acima.
exit /b 0
:fail
echo Falha na instalacao. Verifique Python 3.10 ou superior, conexao e permissoes.
:done
pause
goto menu
