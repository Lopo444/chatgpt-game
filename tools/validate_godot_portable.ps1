param(
    [string]$GamePath = "",
    [string]$GodotPath = ""
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "project_environment.ps1")

$projectRoot = Get-ProjectRoot `
    -ExplicitPath $GamePath

$godot = Get-GodotExecutable `
    -ExplicitPath $GodotPath

Write-Host "Project:" -ForegroundColor Cyan
Write-Host $projectRoot

Write-Host ""
Write-Host "Godot:" -ForegroundColor Cyan
Write-Host $godot

Write-Host ""
Write-Host "Running Godot validation..." `
    -ForegroundColor Cyan

$output = & $godot `
    --headless `
    --editor `
    --path $projectRoot `
    --quit `
    2>&1

$output

$errors = @(
    $output |
    Select-String `
        -Pattern `
            "Parse Error",
            "SCRIPT ERROR",
            "Failed to load script"
)

Write-Host ""

if ($errors.Count -eq 0) {
    Write-Host "PASS: Godot parser validation succeeded." `
        -ForegroundColor Green

    exit 0
}

Write-Host "FAIL: Godot reported script errors." `
    -ForegroundColor Red

$errors

exit 1