@echo off
rem Starts a solo CD Evolved match (map, difficulty and length from a menu).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-CDSolo.ps1" %*
if errorlevel 1 pause
