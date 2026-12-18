@echo off
setlocal
cd /d "%~dp0"
if exist ".sdk\flutter\bin\flutter.bat" set "PATH=%CD%\.sdk\flutter\bin;%PATH%"
if exist "%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" set "PATH=%LOCALAPPDATA%\Android\Sdk\platform-tools;%PATH%"
if /i "%~1"=="devices" (
  call flutter devices
  exit /b
)
docker compose up -d || exit /b 1
cd mobile
if "%~1"=="" goto chrome
if /i "%~1"=="chrome" goto chrome
if /i "%~1"=="edge" goto edge
adb -s "%~1" reverse tcp:8096 tcp:8097 || exit /b 1
call flutter run -d "%~1"
exit /b
:edge
call flutter run -d edge
exit /b
:chrome
call flutter run -d chrome
