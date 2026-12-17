@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist RESULTADOS mkdir RESULTADOS
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; Compress-Archive -Path 'RESULTADOS\*' -DestinationPath 'RESULTADOS_GPU_V517_GPU60.zip' -CompressionLevel Optimal -Force"
if errorlevel 1 exit /b 1
echo [OK] RESULTADOS_GPU_V517_GPU60.zip
exit /b 0
