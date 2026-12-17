param(
    [string]$GodotPath = "",
    [ValidateSet("standard","high","mixed","armor","urban","large","endurance","stress","all")]
    [string]$Scenario = "large",
    [string]$Baseline = "",
    [ValidateRange(1.05,5.0)][double]$Slowdown = 1.35,
    [string]$LogPrefix = ""
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/project_environment.ps1"
$root = Get-ProjectRoot
if (!$LogPrefix) {
    $engine = Get-GodotExecutable -ExplicitPath $GodotPath
    $binary = $engine -replace '_console\.exe$', '.exe'
    if (!(Test-Path -LiteralPath $binary)) { throw "Missing graphical Godot executable $binary" }
}
$scenarios = [ordered]@{
    standard='normal fast'
    high='large fast'
    mixed='mixed large fast'
    armor='armor large fast'
    urban='dense large fast'
    large='infantry extended legacy fast'
    endurance='infantry endurance legacy fast'
    stress='stress legacy fast'
}
$directory = Join-Path $root 'tools/reports'
New-Item -ItemType Directory -Force -Path $directory | Out-Null
$previous = @{}
if ($Baseline) {
    foreach ($line in Import-Csv -LiteralPath $Baseline) { $previous[$line.scenario] = $line }
}
$failures = @()
$tag = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$output = Join-Path $directory "scale_$tag.csv"
foreach ($case in $scenarios.Keys) {
    if ($Scenario -ne 'all' -and $case -ne $Scenario) { continue }
    $options = $scenarios[$case]
    $id = if ($LogPrefix) { $LogPrefix + '_' + $options.Replace(' ','_') } else { "scale_$($tag)_"+$options.Replace(' ','_') }
    $log = Join-Path $directory "$id.log"
    $cpuFile = Join-Path $directory "$id.cpu"
    if (!$LogPrefix) {
        $params = "--path . --disable-vsync --script res://tests/combat_benchmark.gd --quit-after 50000 --log-file tools/reports/$id.log -- $options"
        $p = Start-Process -FilePath $binary -WorkingDirectory $root -WindowStyle Hidden -ArgumentList $params -PassThru
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $peak = 0L
        $cpu = 0.0
        while (!$p.WaitForExit(250)) {
            $p.Refresh()
            if ($p.HasExited) { break }
            $peak = [Math]::Max($peak,$p.WorkingSet64)
            $cpu = $p.TotalProcessorTime.TotalSeconds
        }
        if ($p.ExitCode -ne 0) { throw "$case exited with $($p.ExitCode)" }
        "$id peak $peak cpu $cpu wall $($clock.Elapsed.TotalSeconds) exit $($p.ExitCode)" | Set-Content $cpuFile
    }
    $data = Get-Content -LiteralPath $log -Raw
    if ($data -match 'ERROR:|SCRIPT ERROR|Parse Error') { throw "Engine error in $log" }
    $stats = [ordered]@{scenario=$case}
    foreach ($match in [regex]::Matches($data,'(?m)(\w+)=(-?\d+(?:\.\d+)?)')) {
        $stats[$match.Groups[1].Value] = [double]::Parse($match.Groups[2].Value,[cultureinfo]::InvariantCulture)
    }
    if ((Get-Content $cpuFile -Raw) -notmatch 'peak (\d+) cpu ([\d.]+) wall ([\d.]+) exit 0') { throw "Missing process sample in $cpuFile" }
    $stats.peak_bytes = [long]$Matches[1]
    $stats.cpu_seconds = [double]$Matches[2]
    $stats.wall_seconds = [double]$Matches[3]
    $stats.fps = [Math]::Round(1000000/$stats.mean_us,2)
    $duration = switch ($case) { large {60} endurance {180} default {15} }
    if ($case -eq 'stress') { $duration = 8 }
    if ($stats.progress -lt $duration*0.98 -or $stats.shots -lt 1 -or $stats.decisions -lt 1 -or
        $stats.alive -ge $stats.size -or $stats.size -le $stats.actors -or $stats.p95_us -le 0) {
        $failures += "$case did not sustain the simulation, combat or dispatch"
    }
    if ($Baseline) {
        $old = $previous[$case]
        if (!$old -or [int]$old.actors -ne $stats.actors -or [int]$old.buildings -ne $stats.buildings) {
            throw "Missing or mismatched baseline for $case"
        }
        foreach ($metric in 'mean_us','p95_us') {
            if ($stats[$metric] -gt $Slowdown*[double]$old.$metric) { $failures += "$case $metric exceeded $Slowdown times baseline" }
        }
    }
    $columns = 'scenario','actors','buildings','fps','frames','mean_us','p95_us','max_us','tick_us','motion','collision','scan','los','cleanup','hud','squads_us','orders_us','navigation_us','visual_update_us','setup_ms','draws','net_bytes','peak_bytes','cpu_seconds','wall_seconds','progress','size','alive','shots','decisions','paths_reused','paused_view_us'
    [pscustomobject]$stats | Select-Object $columns | Export-Csv -Path $output -Append
    Write-Host "$case $($stats.fps) FPS, $($stats.progress) sim seconds"
}
Write-Host "Report $output"
if ($failures.Count) { throw ($failures -join ', ') }
