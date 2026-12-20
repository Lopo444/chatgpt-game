# Tempo: 300-actor lookup and direct-control feedback

The neighborhood query keeps its original rectangle, one-cell-margin
formula, and iteration order. Short rectangles still probe the grid.
Wide rectangles search the stable set of occupied cells instead of
probing every empty cell. The set is reset on every rebuild and sorted
only if a wide query needs it. The original query output array is
refilled, not replaced or shared. Bucket membership remains frozen for
the step; callers still read live unit references and apply their own
distance/state checks. No simulation schedules or view quality changed.

The existing direct-control badge identifies infantry and vehicle
ownership and distinguishes active, paused, and released input. The
vehicle badge fits below the crew controls; no new overlay was added.

## Measurements

Windows, Godot 4.4.1, Compatibility headless, standard generated sector,
300 live actors, Balanced, 180 ticks per view/seed at the same simulated
delta. Three serial processes per side. Numbers are the medians of process
summaries; the step figures are real elapsed CPU time around simulation,
not time between rendered frames. The fixture enters first person through
the normal control command and applies the ordinary input adapter.

| Seed / view | Whole step median, ms | Whole step p95, ms | Intel over 180 ticks, ms |
| --- | ---: | ---: | ---: |
| 81213 RTS | 5.86 → 5.68 | 20.22 → 19.47 | 115.52 → 107.64 |
| 81213 first person | 9.20 → 9.20 | 16.66 → 16.06 | 124.60 → 102.79 |
| 81214 RTS | 5.36 → 5.39 | 20.68 → 20.89 | 114.06 → 99.77 |
| 81214 first person | 10.82 → 9.03 | 19.81 → 15.41 | 137.63 → 100.92 |

Intel CPU time fell in all four samples, but whole-step gains were not
uniform. The denser first-person test improved while one RTS tail rose
roughly one percent, within run-to-run spread. These results do not
establish native 1080p first-frame or frame pacing.

The comparison switch in `tests/tempo_300_actor_benchmark.gd` is
`--tempo-stock` (dense rectangular scan and prior clearing strategy).
All sampled actor-state, contact, step-count and path-count hashes matched.
`tests/tempo_sparse_lookup_test.gd` adds 2,880 exact-order comparisons
against the dense path, including negative coordinates, boundary margins,
post-build movement/undeployment and emptied snapshots. Compact control
feedback was checked in the ordinary battle ownership test, including the
tracked crew panel at 960×540; no rendered layout is claimed.
