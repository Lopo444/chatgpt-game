# Battle feedback presentation

The regular RTS selected-unit inspector distinguishes recent confirmed HP
loss from stress. It reads only the same friendly unit the inspector already
tracks, samples at the existing 10 Hz refresh rate, combines repeated losses
for 1.25 seconds, and clears on selection change or recovery. Text carries
the distinction without color. Blood settings, hidden enemy state and game
simulation are untouched.

Small surface contacts on the existing effects path distinguish diffuse dirt,
timber splinters and short metal flashes with existing meshes and materials.
They may use at most 72 pieces of the existing shared 96-piece pool, so a storm
of these contacts cannot evict older effects. Fine detail scales down sooner
(54 live pieces), and lower-priority terrain detail is not cast as shadows.
No new textures, shaders, camera queries, game state or particle emitter nodes.

Run headless from an imported Godot checkout:
`--headless --path . --script res://tests/combat_feedback_presentation_test.gd`
with `FIELD_PORTABLE=1`. This loads a normal generated Quick battle, exercises
its actual selected-unit inspector and damage state, and drives the existing
visual contact entry point for a deterministic resource-cap check.
