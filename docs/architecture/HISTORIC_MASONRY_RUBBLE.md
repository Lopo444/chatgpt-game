# Historic masonry rubble

This is the portable **visual-only** ruin shell used by the existing `Ruins` instantiation. It replaces a raised flat tray and uniform wall blocks with shallow, broken masonry ridges, dust/aggregate shoulders and a mix of larger brick, plaster and stone fragments. The complete authored mesh is 2,816 triangles (portable baseline: 2,740). It uses one opaque StandardMaterial with a packed 1024 x 1024 atlas. The mesh name is deliberately distinct from the old `Rubble` name so the existing private triplanar material override doesn't erase its portable atlas.

The original shell-derived origin, basis, procedural scale and visual envelope are retained. No collision is imported with the mesh. The existing separate low rubble obstruction and pre-existing scattered `Spall`, navigation, cover and saved-state handling are unchanged.

- Editable Blender source: `assets/source/blender/buildings/bld_historic_rubble_v01.blend`
- Runtime GLB: `assets/models/buildings/bld_historic_rubble_v01.glb`
- Rebuild / matched CPU material previews: `blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_masonry_rubble.py -- <repository> <preview-directory> final`. The review output is separate from the project. `baseline` renders the old portable GLB; `candidate` renders without changing runtime files.
- Verify: import headlessly, then `godot --headless --path . --script res://tests/masonry_rubble_test.gd`. It checks silhouette bounds, one surface and real mips, and instantiates the replacement and unchanged low barrier via an actual generated site's existing presentation callback. The same test verifies save-state reconstruction of the ruin and its separate obstacle.

Geometry and diffuse atlas are reproducible from the included deterministic Blender script. The baked aggregate lanes use a 256px resample of [Concrete Debris](https://polyhaven.com/a/concrete_debris) by Amal Kumar / Poly Haven, [CC0](https://creativecommons.org/publicdomain/zero/1.0/), checked in under tools/art_sources; no network, private texture folder or external runtime license dependency is required. Matched images are CPU Blender previews, not GPU or live Godot captures.
