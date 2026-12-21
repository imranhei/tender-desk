@echo off
setlocal
cd /d "%~dp0" || exit /b 1
if not exist "pubspec.yaml" (
    echo Place build-apk.bat in the folder containing pubspec.yaml.
    exit /b 1
)
for %%F in ("android\build.gradle.kts" "android\app\build.gradle.kts" "android\app\src\main\AndroidManifest.xml" "android\settings.gradle.kts") do (
    if not exist "%%~F" (
        echo Missing %%~F. Extract the entire ZIP into a new folder.
        exit /b 1
    )
)
findstr /C:"flutterEmbedding" "android\app\src\main\AndroidManifest.xml" >nul || (
    echo Missing Flutter embedding entry. Restore the main manifest from the ZIP.
    exit /b 1
)
where flutter >nul 2>nul || (
    echo Flutter is missing from PATH. Open a terminal that can run flutter.
    exit /b 1
)
rem Keep downloaded packages beside the project on the same Windows drive.
for %%D in ("%CD%\..\TenderMatePubCache") do set "PUB_CACHE=%%~fD"
if not exist "%PUB_CACHE%\" mkdir "%PUB_CACHE%" || exit /b 1
echo Using Pub cache "%PUB_CACHE%"
call flutter --version || exit /b 1
call flutter clean || exit /b 1
call flutter pub get || exit /b 1
call flutter build apk --release --no-pub || exit /b 1
if not exist "build\app\outputs\flutter-apk\app-release.apk" exit /b 1
echo APK created in "%CD%\build\app\outputs\flutter-apk\app-release.apk"
start "" explorer.exe "%CD%\build\app\outputs\flutter-apk"
exit /b 0
