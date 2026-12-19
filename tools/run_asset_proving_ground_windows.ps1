param(
    [Parameter(Mandatory=$true)][string]$GodotExe,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [ValidateSet('workshop','shed','cottage','kitchen')][string[]]$Assets=@('workshop','shed','cottage'),
    [ValidateSet('clear','overcast')][string[]]$Weather=@('clear','overcast'),
    [switch]$Capture,
    [switch]$EnvironmentOnly,
    [switch]$DetailedKitchenScale
)
$ErrorActionPreference='Stop'
if($DetailedKitchenScale -and ($EnvironmentOnly -or @($Assets).Count -ne 1 -or $Assets[0] -ne 'kitchen')){
    throw 'Use -DetailedKitchenScale only with -Assets kitchen (not -EnvironmentOnly).'
}
$repo=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$exe=(Resolve-Path -LiteralPath $GodotExe).Path
if(!(Test-Path -LiteralPath $exe -PathType Leaf) -or [IO.Path]::GetExtension($exe) -ne '.exe'){throw 'Specify an installed Godot executable.'}
$out=[IO.Path]::GetFullPath($OutputDirectory)
if (($out.TrimEnd('\')+'\').StartsWith($repo.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){
    throw 'Use a scratch directory outside the game checkout.'
}
$null=New-Item -ItemType Directory -Path $out -Force
$run=Join-Path $out ('review_'+(Get-Date -Format 'yyyyMMdd_HHmmss')+'_'+[Guid]::NewGuid().ToString('N').Substring(0,8))
$null=New-Item -ItemType Directory -Path $run
$project=$repo
if($Capture){
    Add-Type -AssemblyName System.Windows.Forms
    $primary=[Windows.Forms.Screen]::PrimaryScreen
    $side=[Windows.Forms.Screen]::AllScreens | Where-Object {
        !$_.Primary -and $_.Bounds.Left -ge $primary.Bounds.Right -and $_.WorkingArea.Width -ge 240 -and $_.WorkingArea.Height -ge 200
    } | Sort-Object {$_.Bounds.Left} | Select-Object -First 1
    if(!$side){throw 'No suitable monitor to the right of the primary display. Use headless checks or an authorized capture environment.'}
    if(-not ('MeridianAssetReviewFocus' -as [type])){
        Add-Type -TypeDefinition 'using System;using System.Runtime.InteropServices;public static class MeridianAssetReviewFocus{[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();}'
    }
    $prior=[MeridianAssetReviewFocus]::GetForegroundWindow()
    if($prior -eq [IntPtr]::Zero){throw 'No known foreground window. Capture was not launched.'}
    $project=Join-Path $run 'project'
    $null=New-Item -ItemType Directory -Path $project
    Copy-Item -LiteralPath (Join-Path $repo 'project.godot') -Destination (Join-Path $project 'project.godot')
    foreach($dir in @('.godot','assets','data','docs','reports','scenes','scripts','src','tests','tools')){
        $from=Join-Path $repo $dir
        if(!(Test-Path -LiteralPath $from -PathType Container)){
            if($dir -eq '.godot'){throw 'Import the game project once before graphical capture.'}
            continue
        }
        $null=New-Item -ItemType Junction -Path (Join-Path $project $dir) -Target $from
    }
    $config="[display]`nwindow/size/no_focus=true`nwindow/size/mode=0`nwindow/size/always_on_top=false`n[application]`nboot_splash/show_image=false`n"
    [IO.File]::WriteAllText((Join-Path $project 'override.cfg'),$config)
    $position=('{0},{1}' -f ($side.WorkingArea.Left+72),($side.WorkingArea.Top+72))
}
$previousAppData=$env:APPDATA
$previousPortable=$env:FIELD_PORTABLE
$previousRight=$env:MERIDIAN_REVIEW_RIGHT_DISPLAY_LEFT
try {
    $env:FIELD_PORTABLE='1'
    if($Capture){$env:MERIDIAN_REVIEW_RIGHT_DISPLAY_LEFT=[string]$side.Bounds.Left}
    foreach($state in $Weather){ foreach($asset in $Assets){
        $case=Join-Path $run ($asset+'_'+$state)
        $null=New-Item -ItemType Directory -Path $case
        $env:APPDATA=$case
        $log=Join-Path $case 'review.log'
        $cli=@('--path',('"' + $project + '"'),'--audio-driver','Dummy','--log-file',('"' + $log + '"'))
        if($Capture){
            if([MeridianAssetReviewFocus]::GetForegroundWindow() -ne $prior){throw 'Foreground changed; remaining captures were not started.'}
            $cli+=@('--windowed','--position',$position,'--resolution','96x72','--max-fps','15')
        } else {$cli+='--headless'}
        if($asset -eq 'kitchen'){
            $cli+=@('--script','res://tools/kitchen_proving_ground.gd','--','--kitchen-proving-ground-v1',('--weather='+$state))
            if($DetailedKitchenScale){$cli+='--detailed-kitchen-scale'}
        } else {
            $cli+=@('--script','res://tools/asset_proving_ground.gd','--','--asset-proving-ground-v1',('--asset='+$asset),('--weather='+$state))
            if($EnvironmentOnly){$cli+='--no-scale-figure'}
        }
        if($Capture){$cli+='--capture'}
        $p=Start-Process -FilePath $exe -ArgumentList $cli -WorkingDirectory $project -WindowStyle Hidden -PassThru
        try{$p.PriorityClass='BelowNormal'}catch{}
        $deadline=(Get-Date).AddSeconds(60)
        while(!$p.HasExited -and (Get-Date) -lt $deadline){
            if($Capture -and [MeridianAssetReviewFocus]::GetForegroundWindow() -ne $prior){
                Stop-Process -Id $p.Id -ErrorAction SilentlyContinue
                throw 'Foreground changed; the review process was stopped.'
            }
            Start-Sleep -Milliseconds 40
        }
        if(!$p.HasExited){Stop-Process -Id $p.Id -ErrorAction SilentlyContinue;throw ("Review timed out: "+$asset)}
        if(Test-Path -LiteralPath $log){Get-Content -LiteralPath $log -Tail 10}
        if($p.ExitCode -ne 0){throw ("Godot review failed: "+$asset+" / "+$state+" ("+$p.ExitCode+").")}
        if($Capture){
            $images=@(Get-ChildItem -LiteralPath $case -Filter 'meridian_proving_ground_v1_*.png' -Recurse -File)
            if($asset -eq 'kitchen'){
                $suffix=if($DetailedKitchenScale){'detailed_user_only'}else{'environment_only'}
                foreach($view in @('eye','cutaway')){
                    if(@($images | Where-Object Name -eq "meridian_proving_ground_v1_kitchen_${state}_${view}_${suffix}.png").Count -ne 1){
                        throw "Missing expected kitchen $view screenshot for $state ($suffix)."
                    }
                }
            }
            if($images.Count -ne 2){throw 'Expected exactly one eye and one tactical/cutaway image.'}
        }
    }}
    if($Capture -and [MeridianAssetReviewFocus]::GetForegroundWindow() -ne $prior){throw 'Foreground changed before verification.'}
    Write-Output ("Review output: "+$run)
} finally {
    $env:APPDATA=$previousAppData
    $env:FIELD_PORTABLE=$previousPortable
    $env:MERIDIAN_REVIEW_RIGHT_DISPLAY_LEFT=$previousRight
}