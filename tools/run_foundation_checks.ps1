param([string]$GamePath = "", [string]$GodotPath = "")
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/project_environment.ps1"
$root = Get-ProjectRoot -ExplicitPath $GamePath
foreach ($script in 'validate_project','tools/validate_assets','tools/check_res_paths','tools/audit_source_complexity') {
    $options = @{GamePath=$root}
    if ($script -eq 'validate_project') { $options.GodotPath = $GodotPath }
    & "$PSScriptRoot/$script.ps1" @options
    if ($LASTEXITCODE -ne 0) { exit 1 }
}
$engine = Get-GodotExecutable -ExplicitPath $GodotPath
function Invoke-SceneCheck([string]$name, [string[]]$parameters) {
    $output = & $engine --headless --path $root @parameters 2>&1
    $output | Set-Content "$root/tools/reports/$name.log"
    $errors = 'SCRIPT ERROR|Parse Error|Failed to load|Assertion failed'
    if ($name -in 'main','tactical','tactical_test','earth_test','operations_test','routes_test','engagement_test','concurrent_test','mobilization_test','interface_test','field_play_test','combat_test','transport_test','scaling_test','command_test','nations_test','motion_test') { $errors += '|ERROR:' }
    $incomplete = $name.EndsWith('_test') -and !($output -match 'tests passed\.|Tactical failures: 0')
    if ($LASTEXITCODE -ne 0 -or $incomplete -or ($output -match $errors)) {
        $output | Select-Object -Last 20 | Out-Host
        throw "$name failed. See tools/reports/$name.log"
    }
    Write-Host "PASS $name"
}
Invoke-SceneCheck main @('--quit-after','3')
Invoke-SceneCheck tactical @('res://scenes/tactical/rts_demo.tscn','--quit-after','3')
foreach ($test in Get-ChildItem "$root/tests" -Filter '*_test.gd') {
    Invoke-SceneCheck $test.BaseName @('--quit-after','1200','--script',"res://tests/$($test.Name)")
}
exit 0
