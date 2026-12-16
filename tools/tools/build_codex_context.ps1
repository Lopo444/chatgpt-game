param([string]$GamePath = "",[string]$Task = "general",[string[]]$Include = @())
$ErrorActionPreference='Stop'
if([string]::IsNullOrWhiteSpace($GamePath)){$GamePath=(Resolve-Path(Join-Path $PSScriptRoot '../..')).Path}
$outDir=Join-Path $GamePath 'tools\reports';New-Item -ItemType Directory -Force -Path $outDir|Out-Null
$out=Join-Path $outDir ("codex_context_{0}_{1}.md" -f ($Task -replace '[^a-zA-Z0-9_-]','_'),(Get-Date -Format 'yyyyMMdd_HHmmss'))
$default=@('project_manifest.json','docs\codex\CODEX_START_HERE.md','docs\codex\CURRENT_STATE.md','docs\codex\KNOWN_ISSUES.md','docs\architecture\SYSTEM_MAP.md','docs\architecture\DEPENDENCY_MAP.md')
$targets=@($default)+@($Include)|Select-Object -Unique
$lines=@("# Codex Context: $Task","","Generated UTC: $([DateTime]::UtcNow.ToString('o'))",'','## Included sources')
foreach($rel in $targets){$path=Join-Path $GamePath $rel;if(Test-Path $path){$lines+="`n## $rel`n";$lines+='```';$lines+=Get-Content $path;$lines+='```'}else{$lines+="- Missing requested context: $rel"}}
$lines|Set-Content $out -Encoding UTF8
Write-Host "Codex context: $out" -ForegroundColor Cyan
