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

## Close-range material scans

The farmland surface now layers in Poly Haven's [Farm Soil](https://polyhaven.com/a/farm_soil)
and [Sparse Grass](https://polyhaven.com/a/sparse_grass), both by Amal Kumar
under CC0 1.0. Farm Soil was already staged in Project Augustus; this
pass uses its 2K diffuse map and keeps its verified 1K normal map. The
two Sparse Grass maps are new. The four bundled source files are
unmodified JPEGs with verified publisher size and checksum.

The new scans fill roughly two game meters per repeat, so the foreground
shows soil clods, roots and stray grass instead of enlarged color patches.
The material blends to the existing landscape palette at long range,
keeps the soil color calmer from walking height, and stays out of paved
roads and water. Performance mode keeps the detail color but skips the
extra normal maps. The scans are available even when optional private
art is absent. No crop models, terrain geometry, or collision changed.

Use the same fixed camera angles with the scan off and on:

```text
godot --path . --script tests/ground_texture_test.gd -- --weather=clear --hour=12 --crop-month=8 --ground-label=before
godot --path . --script tests/ground_texture_test.gd -- --weather=clear --hour=12 --crop-month=8 --ground-label=after
```

The fixture hides foreground plants to make the ground comparison clear.
It captures two eye-level views and one overhead view in Godot's user
folder. Run with `--quality=performance` or `FIELD_PORTABLE=1` to verify
those display paths. Frame timings are short, paused checks, not campaign
FPS or a long-session benchmark.

## Viewing the ground at shallow angles

The terrain already sampled its main materials in world metres. Two
presentation effects made it look stretched: the alternate legacy texture
was sampled at a larger scale, and the near scan gave way to strongly
repeating rows as soon as one projection axis grew wide.

The alternate now repeats at the same size with another orientation. Soil
and grass scans repeat at roughly 1.75 m in both world axes and use explicit
screen gradients with anisotropic samplers. The transition uses the area
covered by a screen pixel and caps extremely oblique footprints. The
shader holds detail farther out by the player but still fades to the map
palette from overhead. Furrows retain readable rows at RTS heights, without
dominating the shallow view, and fine normal maps remain near-camera only.
Performance still skips the scan normal maps. This needs no new texture,
project-wide filtering setting, generation change, or save migration.

```text
godot --path . --resolution 1920x1080 --script tools/ground_perspective_capture.gd -- --capture-label=check --weather=clear --hour=10.7 --bench-ground
```

Repeat on the preceding commit with the same capture script and settings.
The camera fixture uses a procedural field with foreground crops present
for one view and hidden for the remaining ground-only comparisons.
Compatibility/RTX 3070 at 1080p: a short moving camera test was 3.38 ms median
and 3.93 ms p95 before, versus 3.89–3.90 ms median and 4.05–4.12 ms p95 in two
final runs. This is a paused-scene rendering probe, not a full-battle FPS
measurement. The material was also rendered on Vulkan High and in
Compatibility Performance with optional assets disabled.
