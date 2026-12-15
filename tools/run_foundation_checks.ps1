param([string]$GamePath = "")
$ErrorActionPreference='Stop';if([string]::IsNullOrWhiteSpace($GamePath)){$GamePath=(Resolve-Path(Join-Path $PSScriptRoot '..')).Path}
& (Join-Path $PSScriptRoot 'generate_repository_snapshot.ps1') -GamePath $GamePath
& (Join-Path $PSScriptRoot 'validate_project.ps1') -GamePath $GamePath
