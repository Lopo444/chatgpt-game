[CmdletBinding()]
param([Parameter(Mandatory)][string]$GodotPath)

$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'project_environment.ps1')
$project=Get-ProjectRoot
$engine=Get-GodotExecutable -ExplicitPath $GodotPath
$version=(& $engine --version | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4.4.1.stable.') { throw 'Requires Godot 4.4.1 stable.' }
if (!(Test-Path -LiteralPath (Join-Path $project 'assets/local_detail/phase4/motions.res'))) { throw 'The integrated detailed-actor test requires separately installed local assets.' }
$run=Join-Path $PSScriptRoot ('reports/integrated_' + (Get-Date -Format yyyyMMdd_HHmmss) + '_' + [Guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $run | Out-Null
$estate=@('--estate-review-fixture','--live-estate-entry','--estate-generated-furnishings','--estate-furnished-glazing','--estate-save-guard-test')
$cases=@(
    @{name='find-cover'; test='find_cover_order_test.gd'; portable='1'; flags=@(); expected='Find Cover HUD:.*two distinct reachable spots'},
    @{name='quick-default'; test='quick_active_admission_test.gd'; portable='1'; flags=@(); expected='Reinforcement admission true roster=24 points=100'},
    @{name='quick-reserves'; test='quick_active_admission_test.gd'; portable='1'; flags=@('--quick-active-admission'); expected='Reinforcement admission true roster=31 points=10'},
    @{name='living-roster'; test='quick_live_candidates_test.gd'; portable='1'; flags=@('--quick-active-admission','--quick-live-view-probe'); expected='ordered view flag=true.*failures=0'},
    @{name='smoke-flag'; test='layered_field_smoke_test.gd'; portable='1'; flags=@('--layered-field-smoke'); expected='flag=true reusable_checks=6 failures=0'},
    @{name='detailed-pose'; test='field_posture_cue_test.gd'; portable='0'; flags=@('--shared-pose-cues','--require-pose-rig'); expected='Shared posture cue field flag=true checks=9 failures=0'},
    @{name='estate-fit'; test='estate_rts_entry_preflight_test.gd'; portable='1'; flags=$estate; expected='Estate route-derived fit: assigned=3 from 4 preflighted routes'},
    @{name='estate-return'; test='estate_rts_capsule_walk_test.gd'; portable='1'; flags=($estate+@('--estate-rts-entry-staging','--estate-review-walk-ticket','--estate-review-return-test')); expected='Estate paused UI round trip=true interior=false returned early=true'}
)
$before=@{}
foreach($key in @('APPDATA','FIELD_PORTABLE','FIELD_MOTION_OFF','FIELD_SIMPLE_VIEW')) {
    $before[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
}
try {
    foreach($case in $cases) {
        $env:APPDATA=Join-Path $run $case.name
        New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
        $env:FIELD_PORTABLE=$case.portable; $env:FIELD_MOTION_OFF='0'; $env:FIELD_SIMPLE_VIEW='0'
        $log=Join-Path $run ($case.name+'.txt')
        $argsList=@('--headless','--path',$project,'--quit-after','2400','--script',('res://tests/'+$case.test),'--')+$case.flags
        & $engine @argsList *> $log
        $exit=$LASTEXITCODE; $lines=Get-Content -LiteralPath $log
        if($exit -ne 0 -or ($lines -match 'SCRIPT ERROR|RID allocations|ObjectDB instances leaked') -or !($lines -match $case.expected)){
            throw "Integrated case $($case.name) did not pass. See $log."
        }
        Write-Output "$($case.name): pass"
    }
} finally {
    foreach($key in $before.Keys) { [Environment]::SetEnvironmentVariable($key,$before[$key],'Process') }
}
Write-Output "All $($cases.Count) functional cases passed. No native FPS claimed. Reports: $run"
