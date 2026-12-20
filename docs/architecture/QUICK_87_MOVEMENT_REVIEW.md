# Quick #87 isolated movement review

This dedicated Windows/Godot 4.4.1 launcher loads the canonical Quick battle
scene with the real local v5 temperate seed 442217. Normal Quick battles never
load the launcher or movement adapter, even if they use that seed and both
flags. The launcher also requires the exact disposable APPDATA location below.
It never opens an existing save or writes a campaign save.

From the review worktree in PowerShell:

```powershell
$env:FIELD_PORTABLE = '1'
$env:APPDATA = Join-Path (Get-Location) '.quick87-review'
& $godot --path . --headless --script res://tools/live_quick_87_walkthrough.gd -- --quick-87-walkthrough --quick-87-paired-entry --quick-87-dry-run
```

For a user-initiated graphical walkthrough remove both `--headless` and
`--quick-87-dry-run`. Start paused: **V** takes the selected infantry unit,
**Space** resumes, **WASD** moves, **E** toggles the paired doors; back away
if standing in their swing. **V** returns to RTS. This work was verified
headlessly only.

The staged fixture requires the launcher’s actual SceneTree and owned field,
modern public terrain, exact accepted #87 transform, collider and stock
render-buffer digest. It uses the existing refitted .37 paired leaves, the
native 3.30 m front approach (6.80% slope), and existing possession ledger.
Only the locally controlled friendly infantry receives the dedicated
movement layer and canonical-body collision exception. Other units and
the stock body, garrison and routing data remain unchanged. Leaving
possession indoors takes the same actor to a collider-checked native yard
point and clears the exception. The review checks a bounded wider yard ring if the preferred spots are occupied. If every checked spot is blocked, a manual RTS request leaves the player in control and displays a message. The disposable review has no save UI; its diagnostic snapshot query also returns no position rather than reuse an occupied anchor. This does not broaden forced teardown behavior.

This is one empty movement-review house. No furnishing, transparent window,
hit routing, persistence feature, asset changes or normal battle activation
are included.
