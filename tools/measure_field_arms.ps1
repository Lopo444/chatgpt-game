param(
    [string]$GodotPath = "",
    [ValidateSet("Compatibility","Forward","Both")][string]$Renderer = "Compatibility",
    [string]$ReportDirectory = "",
    [switch]$EnvironmentOnly
)
# Wrap the existing 15-second combat benchmark without changing its simulation.
$ErrorActionPreference = "Stop"
. "$PSScriptRoot/project_environment.ps1"
$root = Get-ProjectRoot
$engine = (Get-GodotExecutable -ExplicitPath $GodotPath) -replace '_console\.exe$', '.exe'
if (!(Test-Path -LiteralPath $engine)) { throw "Missing graphical executable $engine" }
if (!$ReportDirectory) {
    $ReportDirectory = Join-Path $root ("tools/reports/arms_" + (Get-Date -Format yyyyMMdd_HHmmss))
}
$null = New-Item -ItemType Directory -Force -Path $ReportDirectory
$out = (Resolve-Path -LiteralPath $ReportDirectory).Path
$device = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
$cases = [ordered]@{"72"="normal fast";"150"="mixed large fast";"300"="infantry legacy fast"}
if ($EnvironmentOnly) { $cases.Remove("150") }
$methods = if ($Renderer -eq "Both") { @("Compatibility","Forward") } else { @($Renderer) }
$rows = @()
foreach ($method in $methods) {
    $flags = if ($method -eq "Forward") { "--rendering-method forward_plus --rendering-driver vulkan" } else { "--rendering-method gl_compatibility" }
    foreach ($key in $cases.Keys) {
        $tag = "$($method)_$key"
        $log = Join-Path $out "$tag.log"
        $options = "--path . $flags --disable-vsync --script res://tests/combat_benchmark.gd --quit-after 50000 --log-file ""$log"" -- $($cases[$key])"
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $game = Start-Process -FilePath $engine -WorkingDirectory $root -WindowStyle Hidden -ArgumentList $options -PassThru
        $peak = 0L
        $cpu = 0.0
        $samples = @()
        $next = 0
        while (!$game.WaitForExit(250)) {
            $game.Refresh()
            if ($game.HasExited) { break }
            $peak = [Math]::Max($peak,$game.WorkingSet64)
            $cpu = $game.TotalProcessorTime.TotalSeconds
            if ($device -and $clock.ElapsedMilliseconds -ge $next) {
                $next = $clock.ElapsedMilliseconds + 900
                $gpu = & $device.Source -i 0 --query-gpu=utilization.gpu,memory.used --format=csv,noheader,nounits 2>$null
                if ($gpu -match '^(\d+),\s*(\d+)') {
                    $samples += [pscustomobject]@{seconds=$clock.Elapsed.TotalSeconds;gpu_percent=[int]$Matches[1];device_mib=[int]$Matches[2]}
                }
            }
        }
        $clock.Stop()
        $text = Get-Content -LiteralPath $log -Raw
        if ($game.ExitCode -ne 0 -or $text -match 'ERROR:|SCRIPT ERROR|Parse Error') { throw "Check $log" }
        if ($method -eq "Forward" -and $text -notmatch "Vulkan .*Forward\+") { throw "Vulkan unavailable, see $log" }
        $stats = @{}
        foreach ($pair in [regex]::Matches($text,'(?m)(\w+)=(-?\d+(?:\.\d+)?)')) {
            $stats[$pair.Groups[1].Value] = [double]::Parse($pair.Groups[2].Value,[cultureinfo]::InvariantCulture)
        }
        if ($stats.actors -ne [int]$key -or $stats.shots -lt 1 -or $stats.progress -lt 14.7 -or $stats.decisions -lt 1 -or $stats.alive -ge $stats.size) {
            throw "Insufficient combat or simulation progress in $log"
        }
        $samples | Export-Csv (Join-Path $out "$tag-gpu.csv")
        # Final 14 seconds avoid load/import work. Sampling is device-wide.
        $during = $samples | Where-Object { $_.seconds -ge ($clock.Elapsed.TotalSeconds-14) }
        $row = [pscustomobject]@{
            renderer=$method
            actors=$stats.actors
            resolution=if ($key -eq "150") { "2560x1440" } else { "1920x1080" }
            fps=[math]::Round(1000000/$stats.mean_us,2)
            worst_fps=[math]::Round(1000000/$stats.max_us,2)
            mean_ms=[math]::Round($stats.mean_us/1000,3)
            p95_ms=$stats.p95_us/1000
            max_ms=$stats.max_us/1000
            cpu_seconds=$cpu
            wall_seconds=$clock.Elapsed.TotalSeconds
            cpu_cores=[math]::Round($cpu/$clock.Elapsed.TotalSeconds,2)
            gpu_percent=if ($during) { [math]::Round(($during | Measure-Object gpu_percent -Average).Average,1) }
            gpu_peak_mib=($during | Measure-Object device_mib -Maximum).Maximum
            peak_working_mib=[math]::Round($peak/1MB,1)
            net_static_mib=[math]::Round($stats.net_bytes/1MB,2)
            frames=$stats.frames
            progression=$stats.progress
            shots=$stats.shots
            decisions=$stats.decisions
            survivors=$stats.alive
        }
        $rows += $row
        $rows | Export-Csv (Join-Path $out "benchmarks.csv")
        Write-Output "$tag  $($row.fps) FPS  $($row.p95_ms) ms p95"
    }
}
Write-Output "Report $out"
