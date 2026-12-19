# Opaque legacy forest crown

This small texture-free mesh is used by two existing paths: the portable canopy/trunk fallback (including desert) and the distant crown behind the mature spruce's existing LOD cutoff. It does not replace the two-surface authored mature spruce close-up, trunk cylinders, or the separate shadow proxy. The silhouette uses a narrow core and overlapping asymmetric branch tiers with irregular drooping tips rather than the stock visual's large stacked faceted slabs.

The mesh retains the exact signed stock bounds, origin, `Crown` name and one opaque vertex-colored surface. There are 574 triangles versus 588 in the old Crown. Seeded transforms, original vertical trunk/crown offsets, batching, near/far visibility and shadow ranges, biome color overrides, forest navigation and existing tree structure remain in the same production code.

- Runtime: `assets/models/terrain/ter_crown_opaque_v01.glb`.
- Editable: `assets/source/blender/terrain/ter_crown_opaque_v01.blend`.
- Rebuild: `blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_legacy_forest_crown.py -- <repo> <preview-dir> final`. Use `baseline` or `candidate` for review without editing runtime files. A 19-tree stand with exact far proxy trunk/finish demonstrates matched edge, tactical and overhead views.
- Verify with headless import, then `godot --headless --path . --script res://tests/legacy_forest_crown_test.gd`. The test exercises forest/snow far batches and a real desert fallback, compares original and authored asset bounds and surfaces, and compares CPU transforms at both MultiMesh submission points using a private in-memory copy of the real generator because the dummy rendering backend cannot return stored per-instance transforms. It can additionally compare runtime palette/LOD/batch/navigation snapshots supplied by `MERIDIAN_CROWN_SNAPSHOT`: save an original snapshot before the asset reference upgrade using `MERIDIAN_CROWN_TEST_LEGACY=1`.

All paint and geometry are original vertex colors. No alpha or image textures were added, and matched CPU Blender images aren't live GPU captures.
