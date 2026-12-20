# Large-battle frame pacing

The existing sector probe deploys the same synthetic roster and performs the same RTS, moving first-person and return-to-RTS sequence. It does not load or change a campaign save. Use Godot 4.4.1 at 1080p. The baseline preset, scene, assets and disabled weather layer are unchanged.

```text
godot --path . --resolution 1920x1080 --script res://tests/sector_handoff_benchmark.gd -- --units=150 --seconds=10 --render-probe --actor-probe
godot --path . --resolution 1920x1080 --script res://tests/sector_handoff_benchmark.gd -- --units=300 --seconds=10 --render-probe --actor-probe
godot --path . --resolution 1920x1080 --script res://tests/sector_handoff_benchmark.gd -- --units=300 --seconds=10 --render-probe --actor-probe --no-close-cover
godot --headless --path . --script res://tests/movement_surface_probe_test.gd
```

The third command hides the close decoration node **for diagnostics only**. It cannot change blockers, terrain deformation, or the renderer used by the normal game. In the initial 300-unit diagnosis, keeping close cover took 31.6 ms median / 38.6 ms p95 per first-person frame, versus 34.3 / 48.7 ms with close cover hidden. This single pair does not imply cover speeds the game up. It rules out a large, obvious gain from switching off that layer in the sampled opening. In the full-detail sample, movement averaged 5.44 ms per physics step, including 2.14 ms in the measured collision section. It was the largest measured script cost. Rendering also showed approximately 7 ms of GPU work per first-person frame. Physics-step, frame and GPU timings overlap and must not be summed.

Changes keep the same fixed-step simulation frequency and terrain/visibility settings. A clear sweep commits just one body transform, using the same final position and ground sample. A blocked or potentially colliding sweep still runs the same Godot collision path. The binary vehicle surface query matches prior road, water, and bridge precedence without computing a slope-dependent speed that the caller would immediately discard. Separation discards out-of-range entries from coarse buckets before asking for their state; every in-range entry keeps its original traversal order. A trial that staggered distant pose updates did not consistently improve frame pacing, so it was removed. Animation timing, player input, and material quality are unchanged.

## Results on the RTX 3070

| Opening first-person sample | Before median / p95 | After median / p95 |
| --- | ---: | ---: |
| 150 units | 10.1 / 13.8 ms | 10.7 / 13.9 ms |
| 300 units, render probe baseline | 36.1 / 51.5 ms | 36.0–37.8 / 51.0–51.3 ms |

The benchmark kept the 150-unit scenario below 16.7 ms for at least 95% of frames. The valid 300-unit retests reduced the movement section to 5.05–5.10 ms per simulation step versus the 5.44 ms detailed baseline; that is not a demonstrated overall frame-rate gain. A separate run that did not capture first-person input was discarded. The older detailed baseline and the separate no-cover sample expose ordinary run-to-run variation, not guarantees or changes attributable to the terrain detail.

The surface fixture checks legacy bridge and water precedence, painted road over water, and generated surface results against the original numeric pace query. The graphical probe also asserts control and movement, camera/selection restoration, and deterministic close foliage after camera jumps. Results describe short opening deployments, not a guaranteed frame rate for late, overlapping, or larger battles.

## CPU-only first-person diagnostic

Use Godot 4.4.1 headless with disposable user data. This uses the existing
deterministic sector handoff roster and ordinary first-person movement.
It draws no native frame. The first 15–45 physics steps are discarded
depending on sample length, then each synchronous simulation step is timed
without counting the wait between steps.

    godot --headless --script res://tests/sector_handoff_benchmark.gd -- --units=300 --headless-cpu-probe --cpu-steps=180

Use 72, 150 or 300 units. The optional sample length is clamped to 60–300
steps; without the probe the original 60-step headless check is unchanged.
Profiling counters are overlapping (for example routing is partly inside
AI), so never add them together or use these results as FPS.

Example Windows runs: 135 sampled steps at 150 units gave ~3.5 ms median
and 11.5 ms p95. At 300 units, repeated runs gave ~7.1–8.1 ms median and
17.9–22.8 ms p95 without drawing. Existing native 1080p results elsewhere
in this document remain the reference for real frame times. Compare each
change on an identical fixture and use a matched native render test to
learn about GPU or presentation cost, not a different engine by default.

An experimental per-tick nearby-unit range cache preserved query order
but did not help the same 300-unit workload consistently; the compared
runs worsened both median and p95. It was not included in production.
