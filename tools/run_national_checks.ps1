param([string]$GodotPath = "")
$ErrorActionPreference = "Stop"
. "$PSScriptRoot/project_environment.ps1"
$root = Get-ProjectRoot -ExplicitPath ""
$engine = (Get-GodotExecutable -ExplicitPath $GodotPath) -replace '_console\.exe$', '.exe'
$previous = $env:FIELD_PORTABLE
try {
    foreach ($mode in 'detailed','portable') {
        $env:FIELD_PORTABLE = if ($mode -eq 'portable') { '1' } else { '0' }
        $log = "tools/reports/nations_$mode.log"
        $params = "--headless --path . --log-file $log --quit-after 1200 --script res://tests/nations_test.gd"
        $clock = [Diagnostics.Stopwatch]::StartNew()
        $proc = Start-Process -FilePath $engine -WorkingDirectory $root -WindowStyle Hidden -ArgumentList $params -PassThru
        $peak = 0L
        $cpu = 0.0
        while (!$proc.WaitForExit(50)) {
            $proc.Refresh()
            if ($proc.HasExited) { break }
            $peak = [Math]::Max($peak,$proc.WorkingSet64)
            $cpu = $proc.TotalProcessorTime.TotalSeconds
        }
        $data = Get-Content (Join-Path $root $log) -Raw
        if ($proc.ExitCode -ne 0 -or $data -match 'ERROR:' -or $data -notmatch 'Nation tests passed\.') {
            throw "Campaign regression. See $log"
        }
        Write-Output $data
        Write-Output "$mode sampled_peak_bytes=$peak cpu_s=$cpu wall_s=$($clock.Elapsed.TotalSeconds)"
    }
} finally {
    $env:FIELD_PORTABLE = $previous
}
