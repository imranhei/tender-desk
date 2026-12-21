@echo off
setlocal
cd /d "%~dp0"
for %%D in ("%CD%\..\TenderMatePubCache") do set "PUB_CACHE=%%~fD"
where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter SDK must be available on PATH.
  exit /b 1
)
call flutter pub get
exit /b %errorlevel%
