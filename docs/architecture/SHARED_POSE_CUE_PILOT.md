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
