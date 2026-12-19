# Manual Grade C cottage walking viewer

The standalone reviewer is optional and isolated. Normal battles, menus, controls, saves, mounts, and combat keep their existing behavior. This tool does not add a new playable battle or test weapons/AI. It opens the same authored California Grade C cottage over the verified native-grade path. Nearby production unit presentation is hidden in this walking-only review.

## Windows launcher

Use an already imported Godot 4.4.1 checkout, the installed Godot executable, and an output directory outside the checkout. No mode edits the repository or uses live APPDATA.

    .\tools\run_cottage_manual_walk_review_windows.ps1 -GodotExe <godot_exe> -OutputDirectory <scratch> -Mode Check
    .\tools\run_cottage_manual_walk_review_windows.ps1 -GodotExe <godot_exe> -OutputDirectory <scratch> -Mode Capture
    .\tools\run_cottage_manual_walk_review_windows.ps1 -GodotExe <godot_exe> -OutputDirectory <scratch> -Mode Interactive
    .\tools\run_cottage_manual_walk_review_windows.ps1 -GodotExe <godot_exe> -OutputDirectory <scratch> -Mode Passive

- **Check** is the default; hidden and headless. It exercises the same preview construction, camera handoff, click/focus/input state, centerline traversal and closure without any OS input. The prior scene witness remains available as documented in COTTAGE_GRADE_C_WALK_REVIEW.md.
- **Passive** opens the same guarded right-display review viewport as Interactive but keeps its native no-focus flag, never installs control callbacks, reports two rendered frames in its isolated marker, and closes. The launcher checks the preexisting foreground for the full run. It does not save a screenshot.
- **Capture** uses the existing no-focus right-side Grade C proving-ground renderer, environment only. It captures static art perspectives; it does not enter walking control or show interactive traversal.
- **Interactive** is an explicit manual action. It requires a suitable display to the right of the primary, isolates user data, and starts a bounded 720×480 no-focus and non-topmost window. The launcher guards preexisting foreground status until the viewer reports passive readiness. Do not click the review window until it says it is ready and the launcher prints its click instructions. The ready viewer allows normal OS focus but does not request it; focus plus a real click are required before walking. There is no cursor capture, warp, or automatic click.

Click the view to enter FPS walking and then use **WASD**. The tested center aisle is intentionally narrow, not a free-roaming interior with furniture collision. **V** alternates exact RTS and FPS camera control without moving the actor. Switching view or losing focus clears motion immediately; click again after returning to the window. **Esc** closes without saving. Moving the viewer outside the designated right-side screen stops the run.

Malformed conditions (missing mode, no right display, invalid startup focus flags/data marker, an out-of-bounds window, or attempt to use the manual tool headlessly without the explicitly simulated check) do not activate movement. The native Passive run was verified on the right display with no foreground change and no possession. The headless Check exercises input gating and movement; it does not verify a human click or keyboard sequence in the Interactive window.
