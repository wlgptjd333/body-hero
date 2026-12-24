@echo off
REM Runs a script from tools\ or training\ with the bundled Python.
set PY=%~dp0python_embed\python.exe
if not exist "%PY%" (
    echo python_embed not found. Start the game once and it will be downloaded.
    pause
    exit /b 1
)
if "%~1"=="" (
    echo Usage: run_python.bat script.py [options...]
    echo   run_python.bat webcam_bridge.py --preview
    echo   run_python.bat list_cameras.py
    echo   run_python.bat collect.py
    exit /b 0
)
set SCRIPT=%~dp0%~1
if not exist "%SCRIPT%" set SCRIPT=%~dp0..\training\%~1
"%PY%" "%SCRIPT%" %2 %3 %4 %5 %6 %7 %8 %9
