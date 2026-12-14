@echo off
setlocal
cd /d "%~dp0"
call flutter run -d chrome
exit /b %errorlevel%
