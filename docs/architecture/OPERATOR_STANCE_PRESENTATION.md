# Core operator stance transitions

The detailed operator now exits its authored rise at the first
crouch-height crossing when the requested destination is crouch. It
still plays the regular authored stance animations, but does not spend
the rest of the rise clip lifting and settling a second time. Reversal
while a prone transition is in progress picks an authored pose near
the current hip height. Foot contacts fade out without replanting
stale anchors during a prone transition. No change to posture rules,
movement, collision, camera, weapon behavior, or the portable fallback.

Godot 4.4.1 on the real detailed operator: settled crouch hip 0.443 m,
prone-to-crouch rise peak 0.604 m before and 0.448 m after; 48 versus
14 fixed ticks in the authored rise clip. The test uses the existing
first-person and RTS posture command and returns control during the
same rise, tests interruption and ground reacquisition, and checks
valid bone poses. It does not measure rendered appearance.

Run `res://tests/operator_stance_transition_test.gd` headless in
detailed mode and with FIELD_PORTABLE=1. Use --stance-trace after the
Godot script-argument separator to display the sampled trajectory.
The existing operator stride and footwork regression tests also apply.
