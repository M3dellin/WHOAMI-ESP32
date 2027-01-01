@echo off
setlocal
title WHOAMI ESP32 - Gravador de Firmware
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0ferramentas\gravar_firmware.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
if not "%RC%"=="0" (
  echo [ERRO] A gravacao nao foi concluida. Leia as mensagens acima.
  echo Dica: segure BOOT, aperte e solte EN/RST, solte BOOT e rode de novo.
  echo Dica 2: para forcar a porta use  GRAVAR_FIRMWARE.bat -Port COM5
)
pause
exit /b %RC%
