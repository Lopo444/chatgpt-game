# Mature spruce

This replaces the solid foliage crown at first-person and near tactical range on generated non-desert battlefields. It is an original editable Blender 5.3 asset with a tapered trunk, short visible lower bough joints, and staggered foliage sprays. Both maps originate in the local rebuild script; no third-party texture or private source is required.

## Runtime budget

- 920 triangles near the camera, two shared surfaces: opaque bark and masked needles. The needle material uses a 0.36 alpha threshold rather than translucency, with mip filtering.
- The bark is 512×512 and the needle atlas is 1024×1024. Both are embedded in the 501,204-byte GLB and packed into the editable `.blend`.
- Trees reuse shared meshes in 60 m MultiMesh batches. Near visibility ends at most 144 m from the batch center, shorter in Performance. The far pair reuses the opaque portable crown and six-sided trunk. A seven-sided proxy casts shadows without drawing the masked cards in that pass.
- Near, far, and shadow batches share a bounding box and each tree's seeded ground anchor. Placement, collision, navigation and desert fallback rules are unchanged. Destruction indexes all four LOD and shadow variants of each tracked tree.
- The mature spruce is the default tree in non-desert biomes; older installed private spruce and the portable crown/trunk remain fallbacks if the new visual cannot be prepared.

## Authoring and testing

The existing trunk, signs of the bounds, alpha pattern, and two-surface budget are unchanged. The refinement redistributes the broad sprays into shallow asymmetric folds; muted lime highlights retain stock alpha and shadow-green samples. It needs no runtime shader changes. The checked original stock asset is available at revision 33ac7586781696728fcb17cbc66b81a9f4709db4. Rebuild the two steps into scratch, then compare results before replacing the runtime asset:

```powershell
blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_spruce_branch_folds.py -- "<stock.glb>" "<review-output>"
blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/grade_spruce_needle_shoulder.py -- "<review-output>/ter_spruce_mature_fold_study.glb" "<review-output>"
```

Review cameras match for eye, tactical and detail views. These CPU Blender renders are not Godot screenshots; GPU frame pacing and lighting under realtime camera movement are not verified by a headless smoke test.

```powershell
godot --headless --path . --script res://tests/spruce_visual_test.gd
godot --headless --path . --script res://tests/procedural_district_matrix_test.gd
```
