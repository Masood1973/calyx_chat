@echo off
title CalyxChat Server
cd /d "%~dp0"
taskkill /F /IM dart.exe >nul 2>&1
echo Starting CalyxChat Server on port 3001...
echo.
if exist ".\android\app\src\flutter\bin\cache\dart-sdk\bin\dart.exe" (
  ".\android\app\src\flutter\bin\cache\dart-sdk\bin\dart.exe" server\auth_server.dart
) else (
  call ".\android\app\src\flutter\bin\dart.bat" run --offline server\auth_server.dart
)
echo.
echo Server stopped.
pause
