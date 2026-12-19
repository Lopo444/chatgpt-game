param(
    [Parameter(Mandatory=$true)][string]$GodotExe,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [ValidateSet('Check','Capture','Interactive','Passive')][string]$Mode='Check'
)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$exe=(Resolve-Path -LiteralPath $GodotExe).Path
if (!(Test-Path -LiteralPath $exe -PathType Leaf) -or [IO.Path]::GetExtension($exe) -ne '.exe') { throw 'Specify an installed Godot executable.' }
$out=[IO.Path]::GetFullPath($OutputDirectory)
if (($out.TrimEnd('\')+'\').StartsWith($repo.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Use an output directory outside the project checkout.' }
if ($Mode -eq 'Capture') {
    # This is the existing no-focus native Grade C art capture, never the manual viewer.
    & (Join-Path $PSScriptRoot 'run_asset_proving_ground_windows.ps1') -GodotExe $exe -OutputDirectory $out -Assets kitchen -Capture -EnvironmentOnly
    return
}
$null=New-Item -ItemType Directory -Path $out -Force
$run=Join-Path $out ('cottage_walk_'+[Guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $run
$userdata=Join-Path $run 'user_data'
$null=New-Item -ItemType Directory -Path $userdata
$project=$repo
$native=$Mode -in @('Interactive','Passive')
$oldAppdata=$env:APPDATA
$oldMarker=$env:MERIDIAN_COTTAGE_REVIEW_USERDATA
$oldEdge=$env:MERIDIAN_REVIEW_RIGHT_DISPLAY_LEFT
$oldPortable=$env:FIELD_PORTABLE
try {
    $env:APPDATA=$userdata
    $env:FIELD_PORTABLE='1'
    if ($native) {
        Add-Type -AssemblyName System.Windows.Forms
        $primary=[Windows.Forms.Screen]::PrimaryScreen
        $side=[Windows.Forms.Screen]::AllScreens | Where-Object {
            !$_.Primary -and $_.Bounds.Left -ge $primary.Bounds.Right -and $_.WorkingArea.Width -ge 800 -and $_.WorkingArea.Height -ge 620
        } | Sort-Object { $_.Bounds.Left } | Select-Object -First 1
        if (!$side) { throw 'No suitable independent display to the right of the primary; native viewer not launched.' }
        if (-not ('MeridianCottageWalkNative' -as [type])) {
            Add-Type -TypeDefinition 'using System;using System.Runtime.InteropServices;public static class MeridianCottageWalkNative {[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();}'
        }
        $foreground=[MeridianCottageWalkNative]::GetForegroundWindow()
        if ($foreground -eq [IntPtr]::Zero) { throw 'No known foreground window; native viewer not launched.' }
        $project=Join-Path $run 'project'
        $null=New-Item -ItemType Directory -Path $project
        Copy-Item -LiteralPath (Join-Path $repo 'project.godot') -Destination (Join-Path $project 'project.godot')
        foreach ($dir in @('.godot','assets','data','docs','reports','scenes','scripts','src','tests','tools')) {
            $from=Join-Path $repo $dir
            if (!(Test-Path -LiteralPath $from -PathType Container)) {
                if ($dir -eq '.godot') { throw 'Import the checkout before the native viewer.' }
                continue
            }
            $null=New-Item -ItemType Junction -Path (Join-Path $project $dir) -Target $from
        }
        $config="[display]`nwindow/size/no_focus=true`nwindow/size/mode=0`nwindow/size/always_on_top=false`nwindow/size/viewport_width=720`nwindow/size/viewport_height=480`n[application]`nboot_splash/show_image=false`n"
        [IO.File]::WriteAllText((Join-Path $project 'override.cfg'),$config)
        [IO.File]::WriteAllText((Join-Path $userdata 'manual-review.marker'),'isolated native review')
        $env:MERIDIAN_COTTAGE_REVIEW_USERDATA=$userdata
        $env:MERIDIAN_REVIEW_RIGHT_DISPLAY_LEFT=[string]$side.Bounds.Left
        $position=('{0},{1}' -f ($side.WorkingArea.Left+60),($side.WorkingArea.Top+60))
        $modeArgs=@('--windowed','--position',$position,'--resolution','720x480','--max-fps','30')
    } else {
        $modeArgs=@('--headless')
    }
    $log=Join-Path $run 'viewer.log'
    $args=@('--path',('"' + $project + '"'),'--audio-driver','Dummy','--log-file',('"' + $log + '"'))+$modeArgs
    $args+=@('--script','res://tools/cottage_manual_walk_review.gd','--','--cottage-manual-review-v1')
    if ($Mode -eq 'Check') { $args+='--scripted-os-independent-check' }
    if ($Mode -eq 'Passive') { $args+='--passive-native-smoke' }
    if ($native -and [MeridianCottageWalkNative]::GetForegroundWindow() -ne $foreground) {
        throw 'Foreground changed before startup. Try again when ready; no viewer was launched.'
    }
    $p=Start-Process -FilePath $exe -ArgumentList $args -WorkingDirectory $project -WindowStyle Hidden -PassThru
    try { $p.PriorityClass='BelowNormal' } catch {}
    if ($native) {
        $ready=if($Mode -eq 'Passive'){Join-Path $userdata 'passive-review-two-frames.marker'}else{Join-Path $userdata 'manual-review-ready.marker'}
        $deadline=(Get-Date).AddSeconds(90)
        while (!$p.HasExited -and !(Test-Path -LiteralPath $ready -PathType Leaf) -and (Get-Date) -lt $deadline) {
            if ([MeridianCottageWalkNative]::GetForegroundWindow() -ne $foreground) {
                Stop-Process -Id $p.Id -ErrorAction SilentlyContinue
                throw 'Foreground changed before the viewer was ready. Viewer stopped to avoid disturbing your active display.'
            }
            Start-Sleep -Milliseconds 50
        }
        if (!$p.HasExited -and !(Test-Path -LiteralPath $ready -PathType Leaf)) {
            Stop-Process -Id $p.Id -ErrorAction SilentlyContinue
            throw 'Viewer did not reach passive manual readiness before timeout.'
        }
        if ($Mode -eq 'Passive') {
            while (!$p.HasExited -and (Get-Date) -lt $deadline) {
                if ([MeridianCottageWalkNative]::GetForegroundWindow() -ne $foreground) {
                    Stop-Process -Id $p.Id -ErrorAction SilentlyContinue
                    throw 'Foreground changed during passive review; viewer stopped.'
                }
                Start-Sleep -Milliseconds 30
            }
            if (!$p.HasExited) {
                Stop-Process -Id $p.Id -ErrorAction SilentlyContinue
                throw 'Passive review failed to close.'
            }
            if (!(Test-Path -LiteralPath $ready -PathType Leaf) -or [MeridianCottageWalkNative]::GetForegroundWindow() -ne $foreground) {
                throw 'Passive review missing its isolated output or foreground verification.'
            }
        } elseif (!$p.HasExited) { Write-Output 'On the right display: click the review to begin. Esc closes it.' }
    }
    if ($Mode -eq 'Check' -and !$p.WaitForExit(120000)) {
        Stop-Process -Id $p.Id -ErrorAction SilentlyContinue
        throw 'Headless check timed out.'
    }
    $p.WaitForExit()
    if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 15 }
    if ($p.ExitCode -ne 0) { throw ('Cottage viewer exited with code '+$p.ExitCode) }
    Write-Output ('Review run: '+$run)
} finally {
    $env:APPDATA=$oldAppdata
    $env:MERIDIAN_COTTAGE_REVIEW_USERDATA=$oldMarker
    $env:MERIDIAN_REVIEW_RIGHT_DISPLAY_LEFT=$oldEdge
    $env:FIELD_PORTABLE=$oldPortable
}
