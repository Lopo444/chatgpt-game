param([string]$GamePath = "")
if([string]::IsNullOrWhiteSpace($GamePath)){$GamePath=(Resolve-Path(Join-Path $PSScriptRoot '../..')).Path}
$rows=Get-ChildItem $GamePath -Recurse -File -Filter *.gd|Where-Object{$_.FullName-notlike'*\.godot\*'}|ForEach-Object{
 $lines=Get-Content $_.FullName;$functions=@($lines|Where-Object{$_-match'^func '}).Count
 [pscustomobject]@{File=$_.FullName.Substring($GamePath.Length).TrimStart('\');Lines=$lines.Count;Functions=$functions;Risk=if($lines.Count-gt500){'HIGH'}elseif($lines.Count-gt250){'MEDIUM'}else{'LOW'}}
}|Sort-Object Lines -Descending
$rows|Format-Table -AutoSize
$report=Join-Path $GamePath 'tools\reports\source_complexity.csv';New-Item -ItemType Directory -Force -Path(Split-Path $report)|Out-Null;$rows|Export-Csv $report -NoTypeInformation
Write-Host "Report: $report"
