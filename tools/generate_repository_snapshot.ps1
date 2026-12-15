param([string]$GamePath = "")
if([string]::IsNullOrWhiteSpace($GamePath)){$GamePath=(Resolve-Path(Join-Path $PSScriptRoot '..')).Path}
$out=Join-Path $GamePath 'docs\codex\REPOSITORY_SNAPSHOT.md'
$lines=@('# Repository Snapshot','',"Generated: $([DateTime]::UtcNow.ToString('o'))",'','## Files')
Get-ChildItem $GamePath -Recurse -File | Where-Object{$_.FullName -notlike '*\.godot\*' -and $_.FullName -notlike '*\tools\reports\*'} | ForEach-Object{$rel=$_.FullName.Substring($GamePath.Length).TrimStart('\');$lines+="- `$rel` ($($_.Length) bytes)"}
$lines|Set-Content $out -Encoding UTF8;Write-Host "Snapshot: $out"
