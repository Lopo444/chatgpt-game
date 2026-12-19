# Larger-sector control handoff

Use Godot 4.4.1 in the normal project. The probe deploys 72, 150 or 300
units in the canonical procedural sector scene, runs three live 3-second
samples (RTS, moving in first person, back in RTS), and verifies the
initial group, camera and pointer are restored. It never opens or writes
campaign saves. The isolated campaign playthrough remains the campaign
lifecycle check.

```text
godot --path . --resolution 1920x1080 --script res://tests/sector_handoff_benchmark.gd -- --units=300
godot --headless --path . --script res://tests/sector_handoff_benchmark.gd -- --units=150
```

## What changed

- Foreground field entry prepares one hidden opening infantry view. Switching
  into the matching actor and configuration consumes it without building a
  new view inside the V-key handler. Other loadouts retain the on-demand
  path. The preparation adds work at field entry rather than making that work
  disappear. Parked fields do not keep an unused opening view.
- A low camera streams one close-up decoration tile per process frame,
  starting with the observer's tile. A camera jump discards stale queued
  tiles. The same seeded grass and crops fill the same neighborhood over
  the next few frames. This does not change pathing, terrain or saves.
- The rendered probe verifies that the hidden view is used once and that the
  nine-tile decoration window converges without changing seeded instances
  after camera jumps.

Measure switching at the first post-draw engine signal, not at the monitor.
Each sample prints median, p95, p99 and worst frame intervals, an average
physics step duration, and the number of processed fixed steps. Vsync and the
frame cap are disabled; timings are local, opening-deployment observations,
not a performance target for prolonged or late battles.

## Local RTX 3070 measurements

Godot 4.4.1, Compatibility renderer, 1080p, one fixed sector. The first
switch was measured in separately launched baseline and patched processes;
the first-person row reports live post-warm-up frame intervals. These short
runs characterize the hitch, not sustained changes in frame rate.

| Units | First switch, before | First switch, after | Patched first-person median / p95 |
| ---: | ---: | ---: | ---: |
| 72 | 272 ms | 49 ms | 5.9 / 11.6 ms |
| 150 | 217 ms | 47 ms | 10.4 / 13.5 ms |
| 300 | 261 ms | 141 ms | 40.0 / 52.0 ms |

The command handler alone fell from 103–105 ms to 2.5–3.4 ms in these
samples; the remaining switch time includes engine rendering and any fixed
steps scheduled before the first draw. At 300 units the first-person frame
intervals were higher than in the original short sample (28.9 / 36.0 ms),
so this is specifically a transition optimization, not a steady-state
speedup. The next performance pass should profile the live 300-unit camera.

Also checked the portable fallback at 72 units, camera-local foliage, the
campaign and RTS handoffs, control groups, the core framework, editor import,
and main startup.

The 300-unit Performance preset also passed the handoff, but still measured 36.1 ms median and 50.5 ms p95 in first person. Reducing graphics quality alone did not produce a smooth 60 fps in this scene.
