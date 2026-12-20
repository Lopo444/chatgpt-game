# Stagecraft integration

This build adds three changes to ordinary MERIDIAN battles:

- The detailed first-person reload reaches a chest pouch, draws a second
  visible magazine prop, and keeps it coupled to the hand until it seats.
  The prop is aligned from the imported mesh bounds rather than assuming
  the mesh origin is the visible center. The old prop leaves below the
  camera first. Reload timing, inventory and world-model animation do not
  change. The portable simple view retains its existing fallback.
- Shift is a paced run in first person: top pace is 88% of the old sprint,
  with eased in/out transitions and a slower, softer carry cycle. RTS and
  AI movement speeds do not change.
- Balanced and High can show a second, lifted translucent dust veil on
  near-camera loose dry ground wakes. Wet, road and Performance effects
  retain their cheaper behavior. The secondary layer shares the existing
  pool and is capped by both quality and distance.

Tests use the normal possession path and imported detailed meshes for the
rifle/pistol pickup, followed by cancel and zero-delta checks, native input
for run speed and handoff, and sampled ground-wake records. These tests
verify phase, placement and effect state, not screenshot occlusion,
rendered aesthetics or rendered FPS.