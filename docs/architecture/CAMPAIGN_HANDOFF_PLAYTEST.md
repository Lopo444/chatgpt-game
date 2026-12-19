# Campaign handoff smoke test

Run from the normal Godot 4.4.1 project:

```text
godot --headless --path . --script res://tests/campaign_handoff_playthrough.gd
godot --path . --resolution 1920x1080 --script res://tests/campaign_handoff_playthrough.gd -- --capture-loop
```

The fixture opens the canonical campaign, uses an isolated test save directory,
deploys a starting formation and stages a repeatable encounter. It selects
a squad, issues a move via the right-click handler, then exercises the V-key
handlers, Space pause/resume, live movement with the actual fixed step,
selection and camera restoration, a scratch save, and a normal withdrawal
through campaign settlement. It does not stage a victory or modify player
saves. With `--capture-loop` it captures the command view, direct view,
paused view, active-roster interval sample, restored command view and return
to the campaign map. Images go to `MERIDIAN_CAPTURES` if set, or a folder
under the Godot user directory. Frame intervals are local spot checks, not
large-battle or extended-session guarantees.

## Playtest findings

- Previously pressing V from a paused campaign resumed the whole simulation
  without a separate decision. V now changes which unit/view the player
  controls without touching the pause state or the squadmates' queued paths.
- Previously the campaign's direct-control input consumed Space, and the
  hidden Earth UI could not act on it. Space now belongs to the foreground
  battle host in both views. It toggles once per press, and does not toggle
  from repeated key events. The direct pointer is released when the battle
  is paused.
- A compact HUD readout identifies the controlled unit or command mode and
  exposes the return and pause keys even when the tactical panels are hidden.
- A live run exposed units queuing on the same exit tile. A bounded lateral
  replan separates nearby units targeting the same exit lane; the battle
  still settles only after the normal exit condition.

Use a fresh engagement for the complete walkthrough. Existing campaign
saves, procedural versions, orders and control group behavior are unchanged.
