# Modular rural roof silhouettes

The shared procedural 8 m cottage now has three roof silhouettes: stock gable, full hip and clipped (half) hip. The existing nine facade IDs do not change. Three IDs use each silhouette through one bounded, immutable lookup; no additional random draws, map data, or save fields are involved.

The Blender file contains two reusable geometry-only parts, `RuralRoofHip` (42 triangles) and `RuralRoofHalfHip` (74 triangles). The full hip removes 20 triangles per cottage relative to the old roof assembly; half hip adds 12. Both include structural eaves/soffits, thin folded ridge/hip seams, and correctly fitted end closures. The stock gable silhouette is retained, with corrected outward face winding on its modular positive-X gable. The wider stock ridge envelope, chimney, foundation, windows, doors, garrison sockets and collision stay where they were. No roof openings or separate colliders are added.

The parts use the existing vertex-alpha roles for masonry, tile and timber. Godot copies them into the existing single cached cottage surface and retains its slate/clay/trim resources. They add no images or surfaces to an individual cottage. The importer resource is cached and not instanced at every building.

- Editable: `assets/source/blender/buildings/bld_rural_roof_kit_v01.blend`
- Runtime: `assets/models/buildings/bld_rural_roof_kit_v01.glb`
- Rebuild: `blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_rural_roof_kit.py -- <repo>`
- `--rural-facades-off` still restores the previous legacy path. For isolated roof A/B comparison while retaining the facade recipes, use `--rural-roofs-off`.
- Test: headless import, then run `godot --headless --path . --script res://tests/rural_roof_kit_test.gd -- --rural-roofs-off`, followed by the same test without the roof flag. It checks all nine fixed-recipe apertures, old bounds, actual intersecting roof surfaces/joins, a single cached surface, and unchanged Quick/campaign layout and facade selection.

Matched review frames are 1080p CPU Blender views imported from the exact Godot cached model geometry, with an approximation of the existing materials, not GPU captures.
