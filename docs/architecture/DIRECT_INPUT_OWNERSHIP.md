# Core direct input ownership

A press belongs to its current control mode. First-person continuous
turning reads held captured events, not global keyboard state. If the
live door claims E, the interaction owns that press through release,
so it cannot simultaneously turn the camera. Q and E still turn
normally when no context claims them.

Held movement repeats cannot cross a focus or pause recapture. Returning
to RTS does not reuse held FPS pan, yaw or sprint keys; a release or
fresh RTS press restores them. Toggle-aim mode now changes on a button
edge, so a repeated down event does not flip twice. No gameplay
movement, tactical permissions, inventories, projectile code, or
simulation outcomes were changed by this input routing.

Run `res://tests/direct_input_ownership_test.gd` headlessly for normal
Quick Battle input/camera handoff. The real campaign cottage witness
`res://tests/direct_input_cottage_ownership_test.gd` requires
`-- --live-grade-c-cottage --grade-c-furniture-collision`. It verifies
that the same hardware E key queues and toggles the authored door,
leaves view yaw unchanged, and does not requeue while held.
