@echo off
setlocal

set "QUARTUS_ROOTDIR=C:\intelFPGA_lite\18.1\quartus"
set "QUARTUS_ROOTDIR_OVERRIDE=%QUARTUS_ROOTDIR%"
set "PATH=%QUARTUS_ROOTDIR%\bin32;%QUARTUS_ROOTDIR%\bin64;%PATH%"

cd /d "%~dp0"

if not exist "%QUARTUS_ROOTDIR%\bin64\quartus_pgm.exe" (
    echo ERRO: quartus_pgm.exe nao encontrado!
    pause
    exit /b 1
)

echo Quartus encontrado:
"%QUARTUS_ROOTDIR%\bin64\quartus_pgm.exe" --version

start "" "%~dp0DE2i_150_ControlPanel.exe"