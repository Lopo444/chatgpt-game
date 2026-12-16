param([string]$GamePath = "")
$ErrorActionPreference = 'Stop'
if([string]::IsNullOrWhiteSpace($GamePath)){$GamePath=(Resolve-Path(Join-Path $PSScriptRoot '../..')).Path}
$manifestPath=Join-Path $GamePath 'data\assets\asset_manifest.json'
if(-not(Test-Path $manifestPath)){throw "Missing asset manifest: $manifestPath"}
$manifest=Get-Content $manifestPath -Raw|ConvertFrom-Json
$issues=New-Object System.Collections.Generic.List[string]
$records=@($manifest.units)+@($manifest.structures)
foreach($record in $records){
 $relative=([string]$record.scene).Replace('res://','').Replace('/','\');$physical=Join-Path $GamePath $relative
 if(-not(Test-Path $physical)){
  if($record.status -notin @('external_asset_expected','placeholder_expected','optional_generator_override')){$issues.Add("Missing required asset: $($record.id) -> $($record.scene)")}
  else{Write-Host "EXPECTED MISSING: $($record.id) -> $($record.scene)" -ForegroundColor DarkYellow}
 }else{Write-Host "FOUND: $($record.id) -> $($record.scene)" -ForegroundColor Green}
}
if($issues.Count){$issues|ForEach-Object{Write-Host $_ -ForegroundColor Red};exit 1}
Write-Host 'PASS: asset-manifest path checks complete.' -ForegroundColor Green
