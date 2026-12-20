# Weathered timber barn

This exterior replaces the placeholder on existing barn lots in large generated
villages. The weatherboards, recessed double carriage doors, gable vents, low
brick footing, and corrugated roof are an original Blender model. The doors are
visual only; the generator still owns collision, garrison, cover, and layout.
The source is `assets/source/blender/buildings/bld_barn_timber_v01.blend`; the
matching GLB and preview scene live under `assets/models/buildings/`.

The runtime uses one mesh and one surface (2,566 triangles), shared by every
barn on the map. Existing Godot mesh import defaults enable automatic LODs and
shadow meshes. A barn gets its own material so the existing damage/fracture
system cannot darken or breach its neighbor. The exterior uses existing weather
values for rain and roof snow; Performance mode skips packed normal/roughness
maps. Color and detail mipmaps are built once and shared, and close-up relief
fades with camera distance to keep the corrugations stable in RTS views. No
private assets, new gameplay objects, or per-frame scripts are needed.

The core refinement keeps all original 2,538 triangle positions and UVs, adds 28 triangles for folded rain flashings over each carriage door and weather rails beneath the gable ends, and uses original vertex color to distinguish recessed boards from the braces and sill wear. The exact signed roof, footing and lot envelope are unchanged. No new textures or runtime shader work are required.

To regenerate from a separately saved pre-refinement source, run Blender in background with `--python tools/refine_timber_barn.py -- STOCK.blend OUTPUT_DIR`. The procedure preserves the packed material preview in the editable source, but exports the same vertex-color-only material binding for Godot.

The two existing color maps are 768 px JPEGs. The 512 px packed maps store OpenGL
normal X/Y, roughness and AO, in that order. Inputs were checked against the
publisher's file checksums. Sources:
- [Weathered Planks](https://polyhaven.com/a/weathered_planks), Dimitrios Savva
  and Dario Barresi, CC0.
- [Rusty Corrugated Iron](https://polyhaven.com/a/rusty_corrugated_iron),
  Charlotte Baglioni, CC0.
- The brick footing uses the previously bundled
  [Mixed Brick Wall](TACTICAL_MATERIALS_AND_WATER.md#shipped-sources).
- [Historic England, High Trees Farm](https://historicengland.org.uk/listing/the-list/list-entry/1446967)
  is a design reference for the silhouette and timber-to-brick transition, not
  imported source art.

After Godot 4.4.1 imports the project, run
`--headless --path . --script res://tests/timber_barn_test.gd` with
`FIELD_PORTABLE=1` and the optional `-- --quality=performance --weather=rain`.
The test covers generated temperate and snow districts and damage isolation.
With a graphical run and `MERIDIAN_CAPTURES` set, it captures the same barn
at eye height and from overhead.
