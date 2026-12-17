# Phase 4 private transfer

Use Python 3.11+, PowerShell 7 and Godot 4.4.1. Close Godot and keep private files outside Git. Preserve the original FBXs and FieldPack. Use each command separately and stop on a failure. Commit or stash unrelated work first.

On the asset PC review the local branch and remote. Publish only the integration branch when ready.

~~~powershell
Set-Location C:\workspace\asset_game
git branch --show-current
git remote get-url origin
git ls-remote origin refs/heads/feature/asset-phase4
git push --set-upstream origin feature/asset-phase4:refs/heads/feature/asset-phase4
~~~

On the main PC review on a separate branch before integrating. Keep a copy of existing local_detail outside the checkout. If an existing installation differs, move it to a unique backup folder before a fresh install. Never overwrite or combine two conflicting packs.

~~~powershell
Set-Location D:\workspace\chatgpt-game
git status --short
git fetch origin
git switch -c review/asset-phase4 origin/feature/asset-phase4
git check-ignore assets/local_detail/phase4/motions.res
~~~

Copy Phase4.zip and Phase4.sha256 to D:\workspace. For a fresh install also copy the original FieldPack.zip there. Use a new extraction directory. Verify the digest against the asset PC. The installer validates source blobs with normalized line endings, binary dependencies exactly, and all 463 original payload files. It reads the base ZIP only when no local_detail exists. It does not invoke the legacy installer. A mismatch stops installation. Restore a backup by moving the new installation aside with Godot closed and returning the old folder.

~~~powershell
$zip = 'D:\workspace\Phase4.zip'
if ((Get-FileHash $zip).Hash -ne ((Get-Content D:\workspace\Phase4.sha256 -Raw) -split ' ')[0]) { throw 'Checksum mismatch' }
Expand-Archive $zip D:\workspace\Phase4Transfer
$install = 'D:\workspace\Phase4Transfer\install_phase4.py'
python $install --project . --base D:\workspace\FieldPack.zip
python $install --project . --verify
$godot = (Get-Command Godot_v4.4.1-stable_win64_console.exe).Source
& $godot --editor --import
pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath $godot
& $godot --script res://tools/phase4_capture.gd
pwsh -NoProfile -File tools/run_scale_checks.ps1 -GodotPath $godot -Scenario large
$env:FIELD_PORTABLE='1'
pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath $godot
Remove-Item Env:FIELD_PORTABLE
git status --short
~~~

Use a full executable path if necessary. Inspect tools/reports and enter a tactical game. Check V possession, I first-person, reload and return to RTS. Verify tactical saves, vehicles and structures before merging. Leave generated imports unstaged.

For a rebuild run Blender 5.3 in background with -P tools/motion_source.py -- C:\GameAnimations\Mixamo C:\workspace\motions.json from C:\workspace\asset_game. Run Godot --headless --script res://tools/bake_motion.gd from that project. After committing code, use python tools/pack_phase4.py ..\FieldDelivery\FieldPack.zip ..\motions.sources.json ..\Phase4.zip with a fresh output name. This uses the current committed tree and keeps all Mixamo-derived animation data private.
