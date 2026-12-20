# Pulse integration

The tactical sensor pass reuses ordered side-filtered candidates when the exact coarse world rectangle repeats. The cache is local to one synchronous pass, separate for each side, and capped at 128 rectangles per side. Once full, misses still take the ordinary query. No geometry, cover, detection, terrain, animation, timing rules or contact states are cached. Actual distance, deployment, obstruction and weather checks run in their original order. Candidate queries outside this pass keep their existing scratch-array contract.

Run `tests/pulse_sensor_candidates_test.gd` in Godot headless for exact ordered membership checks in dense and sparse modes. It exercises both sides, negative coordinates, duplicated rectangles, misses beyond the cache cap and a positive movement witness that is still in the old snapshot but disappears in the next pass.

Run `tests/tempo_300_actor_benchmark.gd` on the latest build and the Contour base using the same settings. It loads two generated sector battles with 300 actors each, observes 180 unpaused ticks in RTS and 180 while controlling one actor directly, and fingerprints unit state, Intel state and native route query count. For a separate instrumented diagnostic run, add `--cpu-breakdown` after the user-argument separator. Navigation timing is included inside decision timing, and collision inside movement; these category counts must not be added as if exclusive.

This is CPU simulation evidence only. It is not a renderer benchmark and does not establish 30 FPS.

In the matched Windows A/B/B/A run, all 16 state fingerprints matched their seed/view reference. Sensor-time averages fell from 102.23 to 93.90 ms (81213 RTS), 103.83 to 92.34 ms (81213 direct), 104.50 to 100.68 ms (81214 RTS) and 100.44 to 93.50 ms (81214 direct) across each 180-tick section. That is about 4–11% less sensor work. Whole CPU-step medians varied by seed/view in both directions, so this does not establish a general frame-pacing gain.

The diagnostic run identified animation and movement as the largest measured first-person CPU categories in both seeds: animation 3.15–3.36 ms/tick and movement 2.68–2.71 ms/tick (collision alone 0.41–0.46 ms/tick, nested). In RTS, animation and movement are each about 1.6–1.8 ms/tick, with decision/route work also sizeable. These are instrumented block averages, not exclusive or exhaustive frame times. Animation and movement remain better targets than further sensor changes for the next pass.

The separate `direct_control_test.gd` mouse-capture assertion failed identically under headless execution on both Contour and Pulse. It is not a verified mouse-capture result; the 300-actor possession and Relay input-path checks are separate.
