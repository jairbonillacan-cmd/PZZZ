@echo off
setlocal
set "PROJECT_DIR=%~dp0"
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"

for /f "usebackq delims=" %%I in (`powershell -NoProfile -ExecutionPolicy Bypass -Command ". '%PROJECT_DIR%\tools\find_godot.ps1'; (Get-GodotExecutables).Gui"`) do set "GODOT_GUI=%%I"

if "%GODOT_GUI%"=="" (
    echo [ERROR] No se encontro Godot Engine en el sistema.
    pause
    exit /b 1
)

echo Abriendo PZZZ en el editor...
start "" "%GODOT_GUI%" -e --path "%PROJECT_DIR%"
exit /b 0
