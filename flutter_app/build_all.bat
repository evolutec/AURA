@echo off
REM Master build script for AURA - builds the Flutter app (Rust core via FFI)
REM Usage: build_all.bat [debug|release]
REM Must be run from flutter_app directory or via full path

setlocal enabledelayedexpansion

set SCRIPT_DIR=%~dp0
cd /d "%SCRIPT_DIR%"

set BUILD_MODE=%1
if "%BUILD_MODE%"=="" set BUILD_MODE=release

echo ========================================
echo  AURA Master Build - Mode: %BUILD_MODE%
echo  Directory: %SCRIPT_DIR%
echo ========================================
echo.

echo [1/2] Building Flutter app (%BUILD_MODE%)...
C:\Users\evolu\flutter\bin\flutter.bat build windows --%BUILD_MODE%
if errorlevel 1 (
    echo ERROR: Flutter build failed.
    exit /b 1
)

echo.
echo [2/2] Copying Rust core DLL to runner directory...
set RUNNER_DIR=build\windows\x64\runner\%BUILD_MODE%
if not exist "%RUNNER_DIR%" (
    echo ERROR: Runner directory not found: %RUNNER_DIR%
    exit /b 1
)
if exist "..\core\target\x86_64-pc-windows-msvc\release\aura_core.dll" (
    copy /Y "..\core\target\x86_64-pc-windows-msvc\release\aura_core.dll" "%RUNNER_DIR%\aura_core.dll"
    if errorlevel 1 (
        echo ERROR: Failed to copy aura_core.dll.
        exit /b 1
    )
    echo aura_core.dll copied to %RUNNER_DIR%\
) else (
    echo WARNING: aura_core.dll not found. Build the Rust core first:
    echo   cd ..\core ^&^& cargo build --target x86_64-pc-windows-msvc --release -p aura-core
)

echo.
echo ========================================
echo  BUILD COMPLETE
echo ========================================
echo Output: %RUNNER_DIR%\aura_app.exe
echo.
echo To run: %RUNNER_DIR%\aura_app.exe

endlocal