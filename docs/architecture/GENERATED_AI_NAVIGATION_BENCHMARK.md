# Generated battle AI and navigation benchmark

Run on Godot 4.4.1 from the repo root, using a dedicated APPDATA folder on Windows and FIELD_PORTABLE=1 if licensed assets are absent:

    godot --headless --path . --rendering-method gl_compatibility --script tests/generated_ai_navigation_benchmark.gd

The fixture instantiates the regular standalone battle scene, sets its normal seed/size/biome parameters, and runs its native generator; there is no test scenario or production controller change. Menu navigation and rendering are not tested. Each of four terrain setups is reconstructed twice. The 24 identical coordination inputs in each field must produce unchanged assignments. The signature covers declared objective claims, resulting red infantry A* route sizes and ending cells, manual acceptance/retention and recovery results. CPU timings are deliberately excluded from the signature. A later implementation may produce a new signature, but the new result must agree with its own reconstruction.

The manual fixture uses real RTS clicks for a six-unit selection. A broad blocker is subsequently applied via the regular navigation topology API to cause rejection, and the suite checks that rejected input and subsequent AI passes preserve accepted routes and player intent. The recovery fixture uses actual generated paths and real grid blocker propagation; setting a stuck timer explicitly triggers the core branch without introducing wall-clock timing or movement sensitivity. Closed goals must not spend A* while parked, and reopening must restore a route. A controlled retry overload hits the configured recovery budget without relying on load timing.

## Baseline on 887255f, Windows Godot 4.4.1

| Seed / map | Actors | Independent closest objectives | Coordinated claims | AI infantry with actual paths | Coordinate p50/p95, µs |
| --- | ---: | --- | --- | ---: | --- |
| 81214 / local temperate | 72 | 5 | 3+2 | 28 | 156/181 |
| 81213 / large forest | 56 | 4 | 2+2 | 22 | 120/135 |
| 81215 / sector desert | 72 | 4+1 | 3+2 | 23 | 155/191 |
| 81212 / large snow | 56 | 4 | 2+1+1 | 22 | 125/183 |

The second independently reconstructed field matched the SHA-256 decision signature in all four cases. All eight runs retained 6/6 accepted manual routes after the rejected replacement, recovered from topology changes, did zero waiting A* calls, and capped overload at eight recovery searches. The comparison against the older independent objective selector uses the same live generated positions (it is not a historical executable or old-commit performance comparison). The timing column measures only AI coordination on a fixed headless snapshot, not route latency, GPU, wall-clock gameplay, frame-time, or a 300-unit stress test. No winning behavior, real-world application, or subjectively better play is inferred.