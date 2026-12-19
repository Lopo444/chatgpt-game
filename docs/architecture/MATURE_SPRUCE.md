# Mature spruce

This replaces the solid foliage crown at first-person and near tactical range on generated non-desert battlefields. It is an original editable Blender 5.3 asset with a tapered trunk, short visible lower bough joints, and staggered foliage sprays. Both maps are generated locally by the rebuild script; no third-party texture or private source is required.

## Runtime budget

- 920 triangles near the camera, two shared surfaces: opaque bark and masked needles. The needle material uses a 0.36 alpha threshold rather than translucency, with mip filtering.
- The bark is 512×512 and the needle atlas is 1024×1024. Both are embedded in the 453,452-byte GLB and packed into the editable `.blend`.
- Trees reuse shared meshes in 60 m MultiMesh batches. Near visibility ends at most 144 m from the batch center, shorter in Performance. The far pair reuses the opaque portable crown and six-sided trunk. A seven-sided proxy casts shadows without drawing the masked cards in that pass.
- Near, far, and shadow batches share a bounding box and each tree's seeded ground anchor. Placement, collision, navigation and desert fallback rules are unchanged. Destruction indexes all four LOD and shadow variants of each tracked tree.
- The mature spruce is the default tree in non-desert biomes; older installed private spruce and the portable crown/trunk remain fallbacks if the new visual cannot be prepared.

## Authoring and testing

Run Blender in the background with the repository directory, a separate output directory, and `authored` mode. For matched baseline renders, use `baseline`:

```powershell
blender -b --factory-startup --threads 3 --python-exit-code 1 --python tools/build_mature_spruce.py -- "<repo>" "<review-output>" authored
```

Review cameras match for eye, tactical and detail views. These CPU Blender renders are not Godot screenshots; GPU frame pacing and lighting under realtime camera movement are not verified by a headless smoke test.

```powershell
godot --headless --path . --script res://tests/spruce_visual_test.gd
godot --headless --path . --script res://tests/procedural_district_matrix_test.gd
```
