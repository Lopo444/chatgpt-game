# Private transfer for Godot 4.4.1

Keep the ZIP, extracted files and original source archives private. Author and license details remain in the originals. Review them before any distribution. Use Python 3.11+.

Close Godot. On the asset PC push feature/military-asset-integration through GitHub Desktop after review. On the main PC commit or stash your own edits first. Run each line separately in PowerShell and stop on any failure or conflict. Review the merge on a separate branch before incorporating it into feature/game-foundation-v2.

~~~powershell
Set-Location D:\workspace\chatgpt-game
git status --short
git fetch origin
git switch feature/game-foundation-v2
git switch -c review/asset-phase3
git merge --no-ff origin/feature/military-asset-integration
git check-ignore assets/local_detail/abrams.glb
~~~

Copy FieldPack.zip and FieldPack.sha256 to D:\workspace. Compare the hash to the original PC before extraction. Use a new extraction directory. If assets\local_detail exists, preserve it by moving the entire directory outside the checkout to a unique backup folder with Godot closed. The installer refuses changed or incomplete installations. It never replaces files. To roll back move the new folder aside and restore the backup.

~~~powershell
$zip = 'D:\workspace\FieldPack.zip'
if ((Get-FileHash $zip).Hash -ne ((Get-Content D:\workspace\FieldPack.sha256 -Raw) -split ' ')[0]) { throw 'Transfer mismatch' }
Expand-Archive $zip D:\workspace\FieldTransfer
python D:\workspace\FieldTransfer\install_private.py --project .
python D:\workspace\FieldTransfer\install_private.py --project . --verify
$godot = (Get-Command Godot_v4.4.1-stable_win64_console.exe).Source
& $godot --editor --import
pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath $godot
$env:FIELD_PORTABLE='1'
pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath $godot
Remove-Item Env:FIELD_PORTABLE
& $godot --script res://tools/field_capture.gd
~~~

Use the full path to your console executable if unavailable on PATH. Verify before import because Godot can regenerate sidecars. Check the log for missing resources, inspect tools/reports and play a tactical battle before accepting the merge. Review git status and leave local overrides and generated import changes unstaged. The manifest indexes GLB material definitions, embedded texture indices, source hashes and sidecars. payload/surfaces/inventory.json records surface provenance. Rebuild from the prepared asset checkout with python tools/private_pack.py ..\NewPack.zip.
