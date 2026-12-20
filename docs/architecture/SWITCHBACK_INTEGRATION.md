# Switchback integration

The formation corridor checker visits each cell in a waypoint's nested squares at most once and stops growing at the narrowest clearance found so far. It uses the live navigation grid, clips rings to the same map bounds as the original, and retains the empty-route result, four-cell radius limit and 99 m cap. It does not save a clearance result that would go stale after geometry changes.

A separate one-tick neighbor-membership cache preserved all 16 generated 300-actor fingerprints, but measured movement CPU was unchanged, slightly improved or higher depending on case (both direct-control cases higher). It was not shipped. Close movement and collision still use the original path.

## Verification

`tests/switchback_navigation_test.gd` compares the old width function with the production code on 688 queries per map in generated temperate, forest and snowy worlds (24 actual long routes in total). It checks corners, live blocked clearance, and the historic numeric cap. Its same-process A/B/B/A CPU test repeated the 688 queries 80 times per sample. Average batch timings: 823.19→361.10 ms, 952.96→356.71 ms, and 764.70→302.41 ms (~56–63% less time). This times the width function, not pathfinding or whole-frame throughput.
