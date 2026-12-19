# Paired-sash croft visual pilot

This exterior is disabled by default. Enable the pilot only for development
on a portable v5 district with FIELD_PORTABLE=1 and --paired-sash-crofts
(Godot user arguments). The existing faction, settlement, lot RNG, collision,
cover, navigation, garrison, terrain and save code are unchanged. No new
path or working door is introduced. This is not an interior feature.

A site must already have the versioned v1/market_smallholding facade and
the StoneCroft meter fit. The fixed-size replacement can only apply within
a 6.75–6.97 m width, 6.28–6.50 m depth and 5.65–6.25 m collision height,
plus perimeter and both entrance approach grade probes. A deterministic
one-in-three bucket using map seed and quarter-metre site center further
limits eligible lots. The hash does not advance world RNG. No windows or
doors are scaled. Old district versions, private/non-portable presentation,
missing or invalid art and sites outside the fit keep the original mesh.

When present, the model source loads lazily from
assets/models/buildings/bld_paired_sash_croft_v01.glb. The template must be a
single opaque, texture-backed mesh without collision, in the expected
meter-space fit. The existing Masonry visual node and all its metadata are
retained; only its mesh and a debug visual marker change. The processed mesh, embedded atlas and material are cached once. A shared mip chain preserves level-zero pixels and avoids distant texture shimmer; no duplicate external texture ships. Original imported resources remain immutable. Existing damage applies to each
site using its own override, and no scene or save record carries the art flag.

## Tests

Use an isolated APPDATA and FIELD_PORTABLE=1. Run this script first with the
feature absent to create the test-only old art save, then run it with the flag.

    godot --headless --path . --script res://tests/paired_sash_croft_pilot_test.gd
    godot --headless --path . --script res://tests/paired_sash_croft_pilot_test.gd -- --paired-sash-crofts

For the missing-fixture check, keep the original source outside the test
checkout (it is not necessary to delete either authored copy):

    godot --headless --path . --script res://tests/paired_sash_croft_pilot_test.gd -- --paired-sash-crofts --expect-old-sash-art

The real California campaign at seed 1735689600 verifies #47 in the normal
sector host. The four fixed Quick fixtures test unchanged placement,
markers, terrain and routes when no site qualifies. The campaign test saves
one damaged old-look building and verifies reconstructed damaged collider
parts and exact recipe on reload. Where only one candidate exists in a
map, a second render-only instance of the same resource is used solely to
assert that damage does not leak its per-site material override.

## Art and source

The asset is an original closed exterior based on the accepted StoneCroft
fit, with four distinct 0.485 x 1.148 m recessed front sash units, 0.185 m
masonry piers, and the standard centered 1.035 m rough doorway. It does
not provide passage through the door or windows. The asset-only Blender
source is assets/source/blender/buildings/paired_sash_croft/bld_paired_sash_croft_v01.blend.
The V2 GLB SHA-256 is
42bd00984fe5a751eca2ed13c60e5fd431db9f16403ec9496ca71135b7ea5ea8.
It contains 2,476 triangles and a single opaque embedded 1K atlas.
The original geometry, trim, glazing and assembly are project-authored;
only the following [Poly Haven CC0](https://polyhaven.com/license) diffuse
maps contributed pixels:

- [Mixed Brick Wall](https://polyhaven.com/a/mixed_brick_wall), Dimitrios Savva.
- [Weathered Planks](https://polyhaven.com/a/weathered_planks), Dimitrios Savva and Dario Barresi.
- [Clay Roof Tiles](https://polyhaven.com/a/clay_roof_tiles), Amal Kumar.
- [White Plaster Rough 01](https://polyhaven.com/a/white_plaster_rough_01), Rob Tuytel.

Matched eye and tactical native art checks used the actual accepted lot
in clear and overcast weather. An additional native clear run selected the imported model through the actual pilot rather than injecting a review mesh. V2 sage muntins are distinct from the
unchanged glazing in front shade. Door grain and brick highlights were
tuned without altering the mesh, placement, budget, or scene lighting.
No private media is bundled. The native art check is not an FPS benchmark.
