# Native two-way traffic benchmark

Use Godot 4.4.1 from the repository root:

    godot --headless --path . --rendering-method gl_compatibility --script tests/two_way_traffic_physics_benchmark.gd

The fixture uses the regular standalone battle scene at generated seed 81214. It deterministically finds a sufficiently open, level portion of the generated terrain. Two same-team cohorts of four existing infantry bodies receive opposite, non-combat movement orders. Other units are excluded from field movement and collision, and selected movers use normal native sweeps. The narrow pass adds two layer-1 rails on the existing heightfield and registers conservative blocker footprints beside the center lane, so a route cannot register as a successful crossing if it skirts around the rails. The open control uses the same center and orders with the rails removed and with the cohorts parallel.

Metrics are measured after 600 fixed native field ticks (10 simulated seconds): successful arrivals, arrivals by direction, first crossings (including outside-mouth escapes), aggregate signed longitudinal progress per cohort, and longest continuous stall before arrival. A stall is <1.5 cm horizontal movement in a tick. A final open-ground check sends a new command while an old route is in flight and requires at least two metres of actual motion toward the replacement goal.

## Baseline on 20f66db

| Fixture | Arrivals | Crossed middle | Seam bypasses | Aggregate progress by cohort | Longest stall |
|---|---:|---:|---:|---:|---:|
| 2.5 m corridor | 0/8 | 4/8 | 0 | 44.23 / 43.02 m | 504 ticks (8.4 s) |
| Open terrain | 8/8 | 8/8 | n/a | 97.49 / 97.38 m | 0 ticks |

This is purposely a diagnosis of motion after routes are supplied. It does not use combat, change production code, certify arbitrary building doors, measure rendered FPS, or prove a synthetic order reflects how players typically click. Only existing player-directed movement endpoints are supplied; movement and collision remain native. Narrow baseline arrival is not baked into the pass criteria (a better controller may improve it). When comparing traffic implementations that use explicit group-planner registration, add the production registration step upstream of these same motion assertions.