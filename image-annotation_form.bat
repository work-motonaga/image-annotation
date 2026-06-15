@echo off
setlocal
pushd "%~dp0" >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Failed to access script directory.
  pause
  exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0image-annotation_form.ps1"
set EXITCODE=%ERRORLEVEL%
popd

if not "%EXITCODE%"=="0" (
  echo.
  echo [ERROR] GUI form execution failed.
  pause
  exit /b %EXITCODE%
)
