@echo off
setlocal
cd /d "%~dp0"
set "tender_device=%~1"
if "%tender_device%"=="" set "tender_device=emulator-5554"
call flutter run -d "%tender_device%"
exit /b %errorlevel%
