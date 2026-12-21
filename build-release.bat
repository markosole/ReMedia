@echo off
setlocal
set "project=%~dp0"
if not exist "%project%pubspec.yaml" set "project=%~dp0App\"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%project%tool\build-release.ps1" %*
if errorlevel 1 (
  echo Release build failed. Read the error above.
  if "%~1"=="" pause
  exit /b 1
)
exit /b 0
