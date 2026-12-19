# Low-roof timber implement shed

The existing rural barn recipe can use this lower, asymmetric saltbox-roof
shed as a second exterior. Two closed sliding carriage leaves sit on the
original centered doorway axis. The auxiliary service bay also remains shut.
A continuous buried footing and thresholds reach the yard grade. The variants
are visual; neither introduces a walk-in space or new collision.

Only explicitly classified barn lots in portable seeded regional layouts can
select this model. Width must be at least 7.5 m and 90% of depth (additional
envelope limits are in the helper). A salted map-seed and quarter-meter lot
hash splits eligible lots without advancing the generator RNG or using a fit
cache. Ineligible lots, unavailable assets, geographic extracts, and private
regional visual routing remain unchanged. Existing saves keep their gameplay
layout and may reconstruct this current cosmetic from the same seed/position.
Use --implement-sheds-off as an A/B diagnostic.

One shared 2,300-triangle surface uses one opaque embedded 1024px color atlas.
Packed into the Blender source and GLB, the atlas reuses vetted
[Weathered Planks](https://polyhaven.com/a/weathered_planks),
[Rusty Corrugated Iron](https://polyhaven.com/a/rusty_corrugated_iron), and
[Mixed Brick Wall](TACTICAL_MATERIALS_AND_WATER.md#shipped-sources).
[HABS implement shed](https://www.loc.gov/resource/hhh.md0462.photos/?sp=19)
and [HABS board-and-batten](https://www.loc.gov/pictures/collection/hh/item/wa0777.photos.367859p/)
informed geometry only. Each instance owns its lightweight weather/fracture
material while sharing one mipmapped color texture. The shader takes a single
atlas sample and does not add a normal-map cost to Performance. Roof crest and
envelope fit the existing collider top and footprint; the low eave leaves
less than 1.02 m of vertical gap at the maximum fit.

Blender source: assets/source/blender/buildings/bld_implement_shed_v01.blend.
Rebuild: blender -b --threads 2 --python tools/build_implement_shed.py -- <repo> <scratch>.
The script regenerates the packed atlas from shipped textures into scratch.

After a Godot 4.4.1 editor import, use separate app data and FIELD_PORTABLE=1:
- --headless --path . --script res://tests/implement_shed_test.gd -- --implement-sheds-off
- --headless --path . --script res://tests/implement_shed_test.gd

The test opens Quick and a genuine California campaign field (only tactical
contact setup is synthetic; region/biome/seed/recipes are not forced).
It checks exact layout RNG state, terrain, collider, marker, cover, navigation,
and damage/save parity. Optional --shed-export exports the same generated
campaign lot in each run for headless art review.
