# Phase 5 offline installation on Windows

Keep both earlier ZIPs. Close Godot. Use Python 3.11+ and Godot 4.4.1. No network is needed after Git synchronization. Only the owner synchronizes. On the development PC inspect `git status -sb`, `git remote -v` and `git branch --show-current`. Confirm origin and feature/tactical-world-phase5 before manually running `git push origin HEAD:refs/heads/feature/tactical-world-phase5` from that branch. Never force push.

On the receiving PC use a separate worktree from a clone after synchronization.

```powershell
git fetch origin
git worktree add -b review/tactical-world-phase5 ../phase5-review origin/feature/tactical-world-phase5
Set-Location ../phase5-review
# Place the three original ZIPs and Phase5.sha256 in a sibling transfer directory
$dir = Resolve-Path ../transfer
if ((Get-FileHash "$dir/Phase5.zip").Hash -ne ((Get-Content "$dir/Phase5.sha256") -split ' ')[0]) { throw "Wrong ZIP" }
Expand-Archive "$dir/Phase5.zip" "$dir/phase5-new"
python "$dir/phase5-new/install_phase5.py" --project . --base "$dir/FieldPack.zip" --phase4 "$dir/Phase4.zip"
python "$dir/phase5-new/install_phase5.py" --project . --verify
godot --headless --editor --import
pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath (Get-Command godot).Source
godot res://scenes/tactical/rts_demo.tscn -- --sector=bavaria
```

Stop on any error. Substitute the actual console executable path if needed. A clean installation stages FieldPack, Phase 4 motion and Phase 5 geography together. An intact existing Phase 4 tree needs only the installer and extracted Phase 5 files. If partial or changed, preserve that tree and use a fresh checkout. Compare manifest revision with Git history. Repeat verification after import. Use ukraine for the second sample. Return to the original worktree to roll back.

Geographic extracts © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [Geofabrik](https://download.geofabrik.de/europe.html), December 16, 2026. The geographic databases are available under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Retain attribution and observe share-alike requirements when distributing derivative databases. Earlier private assets remain separate under their original terms.
