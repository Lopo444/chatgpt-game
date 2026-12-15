param([string]$GamePath = "")
if([string]::IsNullOrWhiteSpace($GamePath)){$GamePath=(Resolve-Path(Join-Path $PSScriptRoot '..')).Path}
$issues=@()
Get-ChildItem $GamePath -Recurse -File|Where-Object{$_.Extension-in'.gd','.tscn','.tres','.json'}|ForEach-Object{
 $text=[IO.File]::ReadAllText($_.FullName);$matches=[regex]::Matches($text,'res://[A-Za-z0-9_./{}|+-]+')
 foreach($m in $matches){$res=$m.Value;if($res-match'[{}|]'){continue};$physical=Join-Path $GamePath ($res.Substring(6).Replace('/','\'));if(-not(Test-Path $physical)){$issues+=[pscustomobject]@{Source=$_.FullName;Missing=$res}}}
}
$issues|Sort-Object Missing -Unique|Format-Table -AutoSize
if($issues.Count){exit 1}else{Write-Host 'PASS: resolved res:// paths exist.' -ForegroundColor Green}
