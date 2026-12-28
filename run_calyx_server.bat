@echo off
title CalyxChat Server
cd /d "%~dp0"
taskkill /F /IM dart.exe >nul 2>&1
echo Starting CalyxChat Server on port 3001...
echo.
call ".\android\app\src\flutter\bin\dart.bat" run --no-pub server\auth_server.dart
echo.
echo Server stopped.
pause
