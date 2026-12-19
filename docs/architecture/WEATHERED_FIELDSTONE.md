# Weathered Fieldstone

This is a visual replacement for the procedural battlefield's distorted sphere.
The asymmetrical shoulders and buried foot provide a readable silhouette at RTS
height and a natural ground contact at eye height. Scale and rotation still come
from the same seeded generator; collision box, obstacle radius, cover
registration, spawn clearance, and saved layout versions are untouched.

- Source: `assets/source/blender/terrain/ter_fieldstone_weathered_v01.blend`
- Runtime: matching `.glb` and wrapper under `assets/models/terrain/`
- One 638-triangle mesh and one rough stone material shared by all boulders.
  Existing per-boulder render nodes are retained. Godot's import has automatic
  mesh LOD and shadow meshes enabled. No new shader or per-frame script runs.
- Original Blender geometry; baked 1024² color and tangent-space relief from
  [Rock 08](https://polyhaven.com/a/rock_08) by Rob Tuytel, Poly Haven, CC0.
  The source scans and bakes are packed in the Blender file, and the bakes are
  embedded in the GLB. Godot can extract copies at import; do not commit them.
  No private assets or separate texture downloads are required to play.

Validate after importing with Godot 4.4.1. Run
`--headless --path . --script res://tests/weathered_fieldstone_test.gd`
with `FIELD_PORTABLE=1` to verify the packaged asset across generated
temperate, forest, desert, and snow maps. Run the same script without
`--headless` at `--resolution 1920x1080` and set `MERIDIAN_CAPTURES` to an
existing writable directory to capture eye-height and overhead views.
The procedural district matrix and Orchard Crossing tests check the surrounding
integration. The geometry budget, not an FPS gain, is the performance claim.
