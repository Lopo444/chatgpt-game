# Cadence integration

The detailed rig resolves its authored sockets when equipment changes, reuses one speed magnitude per animation sample, and avoids reading animation time and shoulder transforms until those respective reload or reach branches need them. Elbow clearance reads one radial magnitude rather than twice. The mixer order, cadence, bone solves and visibility thresholds stay intact. A vehicle suspension refresh calculates grade sine once per axis, and each settled animation step shares only the existing steering bases: straight, full and 0.64 steer. Roll, flat-wheel tilt and terrain probes still run per wheel. Camera lookup remains live.

## CPU and parity checks

A Windows Godot 4.4.1 matched A/B/B/A sampled 300 imported soldier rigs, with 80 active and 220 disabled cases. Active 48-tick batch process medians were 199.181 and 198.995 ms stock versus 194.464 and 194.123 ms candidate, about 2.4% less active batch CPU time. Inactive work was essentially unchanged. A smaller socket-only first pass did not improve the timing; it is not counted. This is a repeated presentation-call test, not rendered FPS.

The enhanced benchmark fingerprints exact animation cursor, transforms, bones, layers, pose-clock flags and attachment state, including near/far and mixer disable/enable transitions after timing. The wheel fixture checks 396 bitwise transforms across steering groups, tracked/wheeled cases, a flat wheel and distance-driven teardown/return; supports are checked against the prior formula on terrain refresh. No new renderer quality or 30 FPS claim follows from either check.

An instrumented 300-actor field run matched all four Pulse gameplay fingerprints. CPU-step timings varied and are not evidence of a whole-battle speedup. Stance transition, pivot contact, adaptive foot contact, first-person stride, Relay and normal menu startup passed.
