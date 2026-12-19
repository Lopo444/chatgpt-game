# Tactical terrain presentation

The playable heightfield and scenic terrain share the same baseline border
positions and lighting normals. The scenic mesh uses the same ground
material as district terrain. Crop and pasture colors fade into irregular
meadow tones near the boundary. Roads and streams continue visually onto
the scenery for a short distance before fading. The backdrop does not
extend navigation, collision, command boundaries, or saves.

In Compatibility rendering, flatter terrain tiles still receive shadows
from buildings and units but don't cast their own. This removes repeating
self-shadow bands on gentle ground while preserving ridge shadows.

This pass changes atmosphere at the boundary, not the map's authored
building and foliage placement. A long-session performance test and
full theater-scale review are separate from the local graphics check.

## Reproduce in Godot 4.4.1

```text
godot --path . --script tests/terrain_transition_test.gd -- --weather=clear --hour=12 --capture-label=after
godot --path . --script tests/terrain_transition_test.gd -- --weather=clear --hour=12 --capture-label=after --local-map
```

The test uses fixed overhead and eye-level cameras, verifies alignment of
all four borders and captures images in Godot's user-data folder. For a
visual comparison against a prior checkout, use the same test with
`--capture-label=before`, which skips assertions about the new mesh.
The test reports short frame timing samples, not gameplay performance.
