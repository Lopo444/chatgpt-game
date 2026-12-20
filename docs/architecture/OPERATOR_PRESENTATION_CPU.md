# Detailed operator presentation CPU budget

Detailed offscreen operators skip viewport and camera lookup as soon
as their animation mixer is inactive. They still release the same
detailed render attachments and stale foot contacts. A reappearing
operator retains the existing bounded re-entry path. Active locomotion
reuses clip and gait-rate tables rather than rebuilding a dictionary
and composing strings at every sample; identical clips only adjust
playback speed. This does not change animation assets, visible LOD
thresholds, simulation, camera, or movement.

Headless check: `res://tests/operator_presentation_cpu_benchmark.gd`
requires the workstation's detailed operator assets. It times real
FieldVisual calls for 220 inactive and 80 active detailed operators.
Two interleaved before/after repeat samples on Windows measured
18.85–22.19 ms before and 6.76–8.33 ms after for 48 inactive-roster
updates: about 0.22–0.32 ms saved per sampled tick, roughly 63% on the
midpoints. Active timings overlapped and no stable active or GPU FPS
gain is claimed. State comparisons include animation cursor, visual
orientation, actor position/orders, feet/contact phase, and bones.
Run the stride-continuity test in detailed and portable mode to cover
the native gait path and unchanged fallback.
