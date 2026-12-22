@echo off
setlocal
cd /d "%~dp0\.."

if not defined GODOT_BIN (
    where godot >nul 2>nul
    if not errorlevel 1 set "GODOT_BIN=godot"
)
if not defined GODOT_BIN (
    where godot4 >nul 2>nul
    if not errorlevel 1 set "GODOT_BIN=godot4"
)
if not defined GODOT_BIN (
    echo ERROR: Godot 4.8 was not found. Add godot.exe to PATH or set GODOT_BIN.
    exit /b 2
)
if not exist "export_presets.cfg" (
    echo ERROR: export_presets.cfg is missing.
    exit /b 3
)
if not exist "build" mkdir "build"

for /f "tokens=1" %%V in ('"%GODOT_BIN%" --version') do set "GODOT_VERSION=%%V"
echo Using: %GODOT_BIN% ^(%GODOT_VERSION%^)
if not "%GODOT_VERSION:~0,3%"=="4.8" (
    echo ERROR: This project is pinned to Godot 4.8.
    exit /b 6
)
"%GODOT_BIN%" --headless --path . --export-release "Windows Desktop" "build\AFTER_ZERO.exe"
if errorlevel 1 (
    echo ERROR: Windows export failed. Check that the matching Godot 4.8 export templates are installed.
    exit /b 4
)
if not exist "build\AFTER_ZERO.exe" (
    echo ERROR: Export command returned without producing build\AFTER_ZERO.exe.
    exit /b 5
)
echo SUCCESS: build\AFTER_ZERO.exe
exit /b 0
