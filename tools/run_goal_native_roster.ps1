[CmdletBinding(DefaultParameterSetName='Native')]
param(
    [string]$GodotPath = '',
    [ValidateRange(24,320)][int[]]$Roster = @(72,150,240,300,320),
    [int[]]$Seeds = @(442217,620193),
    [ValidateRange(8,60)][int]$Seconds = 12,
    [ValidateRange(1,5)][int]$Repeats = 2,
    [ValidateSet('Both','Opening','Churn')][string]$Scenario = 'Both',
    [Parameter(Mandatory,ParameterSetName='Native')][switch]$StartNative,
    [Parameter(Mandatory,ParameterSetName='Dry')][switch]$DryWorkload
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'project_environment.ps1')
$project = Get-ProjectRoot
$engine = Get-GodotExecutable -ExplicitPath $GodotPath
$version = (& $engine --version | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.4\.1\.stable\.') {
    throw 'Provide the installed Godot 4.4.1 stable Windows console executable.'
}
if ($Roster | Where-Object { $_ % 2 -ne 0 }) { throw 'Each roster must be even.' }
if ($StartNative -and !(Test-Path -LiteralPath (Join-Path $project 'assetslocal_detailphase4motions.res'))) {
    throw 'Native capacity requires the local detailed roster assets. Dry workload checks do not.'
}
$revision = (& git -C $project rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0) { throw 'Could not identify the worktree revision.' }
$status = @(& git -C $project status --porcelain --untracked-files=normal)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect the worktree changes.' }

$mode = if ($DryWorkload) { 'dry' } else { '1080p' }
$run = Join-Path $PSScriptRoot ('reports/goal_roster_{0}_{1}_{2}' -f $mode,
    (Get-Date -Format 'yyyyMMdd_HHmmss'), [Guid]::NewGuid().ToString('N').Substring(0,8))
$null = New-Item -ItemType Directory -Path $run -Force
$run = (Resolve-Path -LiteralPath $run).Path
@{
    revision = $revision
    worktree_changes = $status
    engine_version = $version
    seeds = $Seeds
    rosters = $Roster
    seconds_per_view = $Seconds
    repeats = $Repeats
    scenario = $Scenario
    native = -not $DryWorkload
} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $run 'run.json') -Encoding UTF8

Write-Host "Results will be written under $run"
if ($StartNative) {
    Write-Host 'Keep the game window focused and release mouse and keyboard inputs during each case.'
}
$scenarios = if ($Scenario -eq 'Both') { @('Opening','Churn') } else { @($Scenario) }
$previousProfile = $env:MERIDIAN_GOAL_PROFILE
$previousAppData = $env:APPDATA
$previousPortable = $env:FIELD_PORTABLE
$previousMotion = $env:FIELD_MOTION_OFF
$previousArms = $env:FIELD_SIMPLE_VIEW
try {
    if ($StartNative) {
        $env:FIELD_PORTABLE = '0'
        $env:FIELD_MOTION_OFF = '0'
        $env:FIELD_SIMPLE_VIEW = '0'
    }
    for ($repeat = 1; $repeat -le $Repeats; $repeat++) {
        foreach ($count in $Roster) {
            foreach ($seed in $Seeds) {
                foreach ($caseType in $scenarios) {
                    $case = Join-Path $run ("r{0}_{1}_{2}_{3}" -f $repeat,$count,$seed,$caseType.ToLowerInvariant())
                    $null = New-Item -ItemType Directory -Path $case
                    $env:APPDATA = $case
                    $env:MERIDIAN_GOAL_PROFILE = $case
                    $cli = @('--path',$project,'--log-file',(Join-Path $case 'engine.log'))
                    if ($DryWorkload) { $cli += '--headless' }
                    else { $cli += @('--windowed','--resolution','1920x1080') }
                    $cli += @('--script','res://tests/goal_native_roster_probe.gd','--',
                        "--units=$count","--seed=$seed","--seconds=$Seconds",
                        '--quality=balanced','--quick-active-admission','--shared-pose-cues','--layered-field-smoke')
                    if ($caseType -eq 'Churn') { $cli += '--churn' }
                    if ($DryWorkload) { $cli += '--dry-workload' }
                    Write-Host "Run $repeat, roster $count, seed $seed, $caseType"
                    & $engine @cli
                    if ($LASTEXITCODE -ne 0) { throw "Probe failed. Check the report and log in $case." }
                    $report = @(Get-ChildItem -LiteralPath $case -Filter 'roster_probe.json' -File -Recurse)
                    if ($report.Count -ne 1) { throw "Expected one probe result in $case." }
                    Copy-Item -LiteralPath $report[0].FullName -Destination (Join-Path $case 'roster_probe.json')
                }
            }
        }
    }
} finally {
    $env:APPDATA = $previousAppData
    $env:MERIDIAN_GOAL_PROFILE = $previousProfile
    $env:FIELD_PORTABLE = $previousPortable
    $env:FIELD_MOTION_OFF = $previousMotion
    $env:FIELD_SIMPLE_VIEW = $previousArms
}

$results = @(Get-ChildItem -LiteralPath $run -Directory | ForEach-Object {
    Get-Content -LiteralPath (Join-Path $_.FullName 'roster_probe.json') -Raw | ConvertFrom-Json
})
$results | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $run 'results.json') -Encoding UTF8
if ($StartNative) {
    $passing = @($results | Group-Object target_roster | Where-Object {
        @($_.Group | Where-Object { -not $_.valid -or -not $_.meets_30_fps }).Count -eq 0
    } | ForEach-Object { [int]$_.Name } | Sort-Object -Descending)
    if ($passing.Count) { Write-Host "Highest roster passing the cases in this run: $($passing[0])" }
    else { Write-Host 'No tested roster met the 30 FPS and comparable tick criteria in every case.' }
    Write-Host 'Review the RTS and first-person captures before accepting the performance result.'
}
