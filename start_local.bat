@echo off
echo Starting CalyxChat Auth Server on http://127.0.0.1:3001 ...
start "CalyxChat Auth Server" cmd /k ".\android\app\src\flutter\bin\dart.bat run server\auth_server.dart"

timeout /t 2 /nobreak > nul

echo Starting CalyxChat Web App on http://localhost:8080 ...
.\android\app\src\flutter\bin\flutter.bat run -d web-server --web-port 8080
