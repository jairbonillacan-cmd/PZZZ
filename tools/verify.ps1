param(
    [switch]$SkipImport
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
. "$PSScriptRoot\find_godot.ps1"

$godot = Get-GodotExecutables
if (-not $godot.Console) {
    Write-Error "No se encontro Godot_v*_console.exe. Ejecuta winget install GodotEngine.GodotEngine o verifica tu PATH."
    exit 1
}

Write-Host "Usando Godot Console: $($godot.Console)" -ForegroundColor Cyan
Write-Host "Proyecto: $ProjectRoot" -ForegroundColor Cyan

if (-not $SkipImport) {
    Write-Host "`n[1/2] Importando recursos y regenerando cache de class_name..." -ForegroundColor Yellow
    & $godot.Console --headless --path $ProjectRoot --import
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Fallo la importacion de Godot (exit code $LASTEXITCODE)."
        exit $LASTEXITCODE
    }
}

Write-Host "`n[2/2] Ejecutando suite de pruebas headless (res://tests/run_tests.gd)..." -ForegroundColor Yellow
& $godot.Console --headless --path $ProjectRoot -s res://tests/run_tests.gd
$testExit = $LASTEXITCODE
if ($testExit -ne 0) {
    Write-Error "Las pruebas headless fallaron (exit code $testExit)."
    exit $testExit
}

Write-Host "`nVerificacion completada correctamente." -ForegroundColor Green
exit 0
