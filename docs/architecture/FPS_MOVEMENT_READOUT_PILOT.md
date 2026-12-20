# First-person movement readout pilot

Run MERIDIAN with `--fp-movement-readout` to opt in. A compact lower-left
caption acknowledges crouch, prone, and walk. Ordinary standing is quiet.
A movement-blocked caption appears only after 380 ms of continuous command
without meaningful horizontal velocity; one transient motion sample does
not clear it. Releasing movement, losing focus, pausing, equipping a
contextual tool or returning to RTS clears the pending signal.

The label is first-person-only, does not consume input, and never writes
movement, camera, or simulation state. No new assets, world scans or
camera effects. The regular handoff has no label when the flag is absent.

Automated test: `godot --headless --path . --script
res://tests/fp_movement_readout_test.gd -- --fp-movement-readout`.
Run without the flag for the stock check. Both exercise the actual
first-person handoff; they do not verify physical screen readability.
