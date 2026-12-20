# Shared posture cue pilot

Opt in with `--shared-pose-cues`. A player-issued infantry posture change
from either camera mode sends the same semantic action to a bounded
field-local presentation channel. A small original fabric cue is emitted
by the existing spatial audio pool, independently of camera ownership.
Pausing freezes the cue clock; no sound replays on a camera switch.
Rapid overrides replace pending cues for the same actor, and a retired or
unavailable actor does not replay a queued presentation action.

No weapon logic, pose handling, simulation clock, roster, save format, or
behavior without the flag was changed. The new cue is deliberately quiet.
The opt-in caps simultaneous pending presentation cues at eight; this
does not limit actors or orders. Clip synchronization for additional
animation actions can be added after checking this pilot in the renderer.

Test with `tests/presentation_cue_channel_test.gd` and
`tests/field_posture_cue_test.gd` (with and without the flag). The latter
uses an actual generated field, ordinary RTS/first-person controls and
handoff in both directions. It verifies cue dispatch and readable game
state, not audio quality or frames per second.

The detailed first-person view now reads the same visual phase when the
pilot is enabled. A small eased offset peaks near the fabric cue, returns
smoothly to zero, and is attenuated in focused view. Switching views does
not reset the clock; stock animations, posture state, and simulation
parameters remain authoritative and unchanged. The calculation is only
read by the local detailed view, not by each world actor.

For the detailed asset proof, run the field test with
`--require-pose-rig --shared-pose-cues` against the local detailed game
assets. The real foreground assembly must be present and apply a nonzero
visual transition during the cue. This verifies timing and binding, not
visual quality or FPS.
