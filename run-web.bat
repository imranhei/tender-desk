@echo off
setlocal
cd /d "%~dp0"
call flutter run -d chrome --web-hostname=localhost --web-port=5173
exit /b %errorlevel%
