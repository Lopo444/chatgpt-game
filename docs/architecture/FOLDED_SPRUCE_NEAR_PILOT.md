# Temperate near spruce art pilot

This is disabled by default. Godot user argument --spruce-near-folded enables
the alternate near needle art only for portable (FIELD_PORTABLE=1), temperate,
non-snow landscapes on Balanced or High. Performance, non-portable/private
presentation, forest, snow, desert, and unavailable or incompatible source
art all retain their existing routes. The pilot changes only the mesh served
to ForestCanopiesNear batches, never the plants themselves.

The folded spruce preserves the original opaque bark surface (248 triangles),
both materials' shader settings and the alpha-scissored 672-triangle needle
surface budget. The new needles use the original atlas regions with shallow
folds and a restrained RGB shoulder on bright needles. The 1024x1024 alpha
bytes, alpha threshold 0.36, cull/filter settings, baked batch anchors,
positions, count, bounds, visibility distances and far/trunk/shadow passes
are unchanged. Alpha is verified against the original atlas before activation.
The renderer caches one shared replacement template and one mipmapped albedo
per process. It does not build a mesh or allocate an atlas per chunk/site.
Original game snapshots, navigation, obstacles, RNG and damage indexing do not
use the visual flag.

The original art is derived from MERIDIAN's own MatureSpruce. The alternate
source file assets/models/terrain/ter_spruce_mature_folded_v01.glb SHA-256 is
95c6b5e7a922d1b6c5c9c2a3601c09922f78fcb17843c04e9f2d69b987d20533. Godot uses
embedded image mode 3, so the GLB and scoped import settings are the only
runtime asset sources; do not add extracted textures. Where unpacked source
art is useful, use a separate Blender authoring source, not the runtime
resource cache or the optional private visual pack.

Headless tests compare the exact California campaign-location sector generator
at seed 1735689600 and normal Quick temperate generation. The known California
near batch ForestCanopiesNear_75_135 retains all 21 trees and the 131.72 m
Balanced cutoff. The test also covers snow weather, snow/forest/desert biomes,
Performance, private/non-portable routing, and missing-art fallback. Run in
an isolated APPDATA:

    godot --headless --path . --script res://tests/folded_spruce_near_test.gd
    godot --headless --path . --script res://tests/folded_spruce_near_test.gd -- --spruce-near-folded
    godot --headless --path . --script res://tests/folded_spruce_near_test.gd -- --spruce-near-folded --quality=performance

One headless run measured 49 ms of cold preparation on this PC and one shared 5,592,404-byte uncompressed RGBA mip atlas (~5.33 MiB). No per-stand atlas or per-frame processing is added.
It does not establish frame-rate or GPU memory. Native art A/B before
integration used a scratch near-batch-only replacement, not a normal game
launch of this opt-in implementation.

## Blender source

The editable original-derived mesh, packed original-derived textures and
provenance are in assets/source/blender/terrain/mature_spruce_folded/.
The original spruce was authored with generated bark and needle maps.
Blender's re-export retains oriented triangle positions, UVs and encoded
texture bytes but slightly quantizes normals. Keep the pinned runtime GLB
for exact rendered equivalence rather than re-exporting it automatically.
