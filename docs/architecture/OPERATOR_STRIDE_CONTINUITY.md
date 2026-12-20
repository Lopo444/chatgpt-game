# Detailed operator gait continuity

Normal detailed operators now retain the normalized stride cursor when
blending between the march, run, and dash loops. Crouch, prone, and
other authored transitions do not borrow standing phase. A separate
start/stop deadband keeps small velocity changes from alternating idle
and locomotion. These changes do not control actual movement or input.

Distance sampling has hysteresis, keeps a single manual mixer writer,
and caps the pose time after a hitch. Offscreen time is discarded before
the unit resumes its current stance; old terrain foot contacts are reset.
The portable model path does not instantiate the detailed sampler.

Run `res://tests/operator_stride_continuity_test.gd` headlessly with
`FIELD_PORTABLE=0` on an installation with the detailed operator assets,
and with `FIELD_PORTABLE=1` to cover the portable fallback. The detailed
case checks real-bone finiteness and direct animation cursor continuity
across march and run. No additional native preview or save is required.
