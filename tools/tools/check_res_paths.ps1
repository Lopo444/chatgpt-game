param([string]$GamePath = "")
$ErrorActionPreference = 'Stop'
if (!$GamePath) { $GamePath = Join-Path $PSScriptRoot '../..' }
$root = (Resolve-Path $GamePath).Path
$manifest = Get-Content "$root/data/assets/asset_manifest.json" -Raw | ConvertFrom-Json
$optional = @($manifest.units + $manifest.structures | Where-Object {
    $_.status -in 'external_asset_expected','placeholder_expected','optional_generator_override'
} | Select-Object -ExpandProperty scene)
$failed = $false
foreach ($file in Get-ChildItem $root -Recurse -File -ErrorAction Stop | Where-Object { $_.Extension -in '.gd','.tscn','.tres','.json' }) {
    $source = $file.FullName.Substring($root.Length+1).Replace('\','/')
    if ($source -match '^(\.godot|tools/reports)/') { continue }
    foreach ($match in [regex]::Matches([IO.File]::ReadAllText($file.FullName),'res://[A-Za-z0-9_./{}|+-]+')) {
        $path = $match.Value
        if ($source -like 'tests/*_test.gd' -and $path -like 'res://tools/reports/*.png') { continue }
        if ($source -eq 'tools/bake_motion.gd' -and $path -eq 'res://../motions.json') { continue }
        if ($source -eq 'tools/shadow_survey.gd' -and $path -eq 'res://tools/reports/shadow_') { continue }
        if ($path -match '[{}|]|/$' -or (Test-Path -LiteralPath (Join-Path $root $path.Substring(6)))) { continue }
        if ($source -like 'data/tactical/map_generation*.json' -and $path -like 'res://assets/tactical/*') {
            Write-Warning "Optional generator override $path"
        } elseif ($source -match '^data/(assets/asset_manifest.json|units/)' -and $path -in $optional) {
            continue
        } else {
            Write-Host "Missing $path in $source"
            $failed = $true
        }
    }
}
if ($failed) { exit 1 }
exit 0
