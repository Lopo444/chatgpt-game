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

## Bedded core model refinement

The modern portable production slot now uses the same original rock shaped
into an asymmetric erosion ledge and upper bedding shelf. The edit moves
236 existing vertices by more than 23 mm (maximum 133 mm at reference size);
it is geometry, not a brightness pass. The 226 buried/base vertices, signed
bounds, all UVs, triangles, UV islands, baked images, and original material
are unchanged. Normal and tangent frames follow the deformation; the original
geometry LOD import settings are unchanged. No additional instance, render
surface, texture, or renderer feature is introduced.

The canonical stock input is the exact prior GLB from Git revision
3ddbc74fac017a9e247b7591dc8acf5ff966d504. Extract it to a scratch file; to
reproduce the byte-verified model with Blender's bundled NumPy, run:

    blender -b --threads 2 --python-exit-code 1 --python tools/build_bedded_fieldstone.py -- <stock.glb> <new.glb>

The original texture credit above still applies; the refit introduces no
sources. The editable Blender object has both shipped maps packed. The
generated binary (rather than Blender's generic re-export) preserves the
exact stock UV/index/material/atlas payloads. Placement, cover, colliders and
transform invariance were compared through the normal large battlefield
scene for temperate 81210, forest 81213, desert 81215 and snow 81212.
