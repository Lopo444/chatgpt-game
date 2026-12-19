# Rural road bridge

The original standalone river crossing was a flat gray 24×7 m slab. Its authored visual is now a weathered aggregate deck over a darker masonry edge and bank abutments. Chamfered limestone coping gives both camera modes a clear edge without implying tall railing collision; low end stones taper into the road, with a few cast runoff openings between them.

## Runtime and scope

- 1,754 triangles, one shared mesh and material, and one 1K atlas. Import-generated mips are enabled. No new collider, navigation layer, light or node-per-stone construction.
- The asset spans 24×7 m at reference size; procedural size still sets X/Z scale. The authored wearing surface is modeled at local y=+0.35, and the original `BoxShape3D` remains exactly 24×0.70×7 m. The visible curb is low, and the abutment foundations extend below the non-solid visual deck. No route/physics changes.
- Used for existing standalone generated river crossings. Modern district maps already grade and paint roads through water via the existing district code; this update does not add or relocate bridges there.
- Asphalt aggregate and coping are procedural originals. The 512×512 masonry quadrant incorporates the retinted and downsampled Stone Block Wall diffuse scan by Amal Kumar / Poly Haven ([source](https://polyhaven.com/a/stone_block_wall), [CC0](https://polyhaven.com/license)). The runtime GLB embeds only the combined atlas. It does not depend on raw diffuse, normal or roughness downloads.

## Rebuild and verify

```powershell
blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_rural_bridge.py -- "<repo>" "<review-output>" authored "<path to stone_block_wall_diff_1k.jpg>"
godot --headless --path . --script res://tests/rural_bridge_test.gd
godot --headless --path . --script res://tests/movement_surface_probe_test.gd
godot --headless --path . --script res://tests/first_battle_test.gd
```

Use `baseline` instead of `authored` (with no image argument) for the matched 1080p comparison. The optional scan argument reproduces the final masonry quadrant; omitting it uses a procedural backup. Before/after views are low-priority CPU Blender reference renders, not in-game performance measurements.

## Drain runoff and limestone texture pass

The updated atlas carries irregular runoff below the existing scuppers across the
trim into the stone face. Staggered courses use the same approximate world-scale
height on the long faces and around the abutment corners. It preserves all
original positions, normals and triangle indices, one material, one 1K atlas
and the original deck/abutment bounds. Asphalt atlas pixels are unchanged.
The editable packed Blender model is in
assets/source/blender/terrain/rural_bridge_weathering/. Use the checked-in
GLB for bit-exact geometry; a fresh Blender re-export slightly quantizes
encoded custom normals. The weathering is original and the original
[Amal Kumar stone](https://polyhaven.com/a/stone_block_wall) is [CC0](https://polyhaven.com/license).

Verified on the original standalone Coastal seed 81237 in both clear and
overcast lighting, with the stock mip filter and atlas mipmaps, plus the original
bridge, movement surface and first-battle suites. The old model can be
submerged or sit above either approach, depending on the seed. This texture
pass does not fix those terrain and landing offsets or add this bridge to
modern district generation.
