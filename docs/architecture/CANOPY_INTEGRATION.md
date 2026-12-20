# Canopy: bounded foliage reuse and smoother stance camera

The first-person foliage window still activates one tile per update, with
at most nine active tiles. Up to six recently used visual tiles stay
hidden and can be reused when the camera turns back. Incoming tiles are
protected when evicting old ones. Reactivation resets crop mesh selection
so the same near/far logic runs as for a fresh tile. A terrain disturbance
invalidates affected active tiles, hidden tiles and crop row data.

## Matched Windows headless measurements

Repeated 1.3 metre moves across an existing boundary in real generated
forest and farmland. Six serial trials, alternating three cache-off with
three cache-on, each 90 updates. Timing sums the CPU time spent inside
the streaming update, not frame intervals or GPU work.

| Generated area and quality | Fresh builds before → after | Median summed update time |
| --- | ---: | ---: |
| 81213 forest, Balanced | 57 → 12 | 37.4 → 9.8 ms |
| 81210 farmland, Balanced | 57 → 12 | 26.1 → 9.0 ms |
| 81213 forest, Performance | 57 → 12 | 18.5 → 5.2 ms |
| 81210 farmland, Performance | 57 → 12 | 12.4 → 4.9 ms |

The camera-driven test verifies identical active sets, transform and count
fingerprints, and crop LOD at every compared step; also checks the
two-strip reversal and rebuilds a disturbed hidden tile. Sampling was not
a native render, GPU-memory measurement or proof of a higher FPS. The
six hidden nodes exchange some bounded memory for less repeated CPU work.

The first-person eye offset now eases into crouch/prone positions.
A real possession/crouch test measured the largest one-tick eye-velocity
change at 3.70 m/s before vs. 0.65 m/s after. At 30 and 60 updates per
second, sampled trajectories match within 0.1 mm. Zero-step pause and quick
reversal passed; the actual character body and RTS view are unchanged.

Normal RTS/direct handoff, detailed-model stride, and campaign handoff
tests pass. Four procedural fingerprints for the rainy generated world
remain identical to the existing control. No save, asset or graphics
preset change is required.
