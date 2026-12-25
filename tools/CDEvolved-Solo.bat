@echo off
rem Starts CD Evolved alone (practice or a match, from a menu).
if not exist "%~dp0Start-CDSolo.ps1" (
  echo Extract the whole zip into a folder first, then run this file there.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-CDSolo.ps1" %*
if errorlevel 1 pause
