# Plaster Farmhouse

An original Blender exterior for existing farmhouse lots in large generated
villages. The pitched roof, chimney, stone footing, recessed windows, shutters,
front and rear doors, and gutters sit on the existing 8 m reference shell.
The doors are exterior dressing; this change does not add walkable interiors.

- Source: `assets/source/blender/buildings/bld_farmhouse_plaster_v01.blend`.
- Runtime: matching GLB and Godot preview scene in `assets/models/buildings/`.
- One shared 5,314-triangle mesh, one material surface and one visible mesh
  instance per authored lot. The stock Godot import enables mesh LOD and shadow
  meshes. No extra per-frame script runs.
- Existing placement, order of random draws, scale, collision, garrison and
  cover remain generator-owned. No new saved data or private asset dependency.
  Brick cottages, barns, other building types and compact maps retain their
  previous models. Where the complete private shell kit selects the farmhouse
  look, the previous underlying hierarchy is retained.
- Vertex alpha tags the roof, trim, glass, wall and chimney. Authored UVs follow
  the roof pitch; material selection, weather and breach use the existing
  masonry shader. Each lot keeps its own damage material. Blender preview
  textures are packed. The Godot GLB references no new texture assets.
- Visual reference (not imported art): [Historic England's Vale of Pickering
  farmstead study](https://historicengland.org.uk/research/results/reports/8043).
  Portable plaster, clay and brick scans are the previously bundled
  [Poly Haven CC0 sources](TACTICAL_MATERIALS_AND_WATER.md#shipped-sources).

Run Godot 4.4.1 editor import, then
`--headless --path . --script res://tests/plaster_farmhouse_test.gd` with
`FIELD_PORTABLE=1`. The test checks generated temperate and snow villages and
verifies material masks, roof UVs, shared geometry, collider scale, cover,
garrison markers, weather, and per-building damage. In graphical mode it
captures the old and new exteriors on the same generated lot and reports
short matched-camera render samples. Those samples are not large-battle
performance measurements.

## Optional board-and-batten shutter variation

Off by default. `--farmhouse-shutter-variant` enables the optional authored
shutter GLB on a deterministic 2-of-9 selection of existing portable,
modern v5 temperate farmland lots using the mixed relief profile. The
site key is map seed and quarter-metre lot coordinates, salted for this
variant. It does not consume the battle RNG, change save data, or select
non-farmhouse geometry. California farmhouse #5 remains entirely stock.

Only the eight shutters on the broad walls are eligible: the new board
and batten fronts use the original leaf and rail footprints, with a sun-faded
finish baked into vertex colors. No additional shader or texture sampling.
There is still one render surface with the original 5,314 triangles and
10,322 vertices, using the original per-lot masonry material and weather.
No new textures, colliders, gameplay entrances, navigation data, or
render nodes are added. The imported mesh is checked once against the
stock shell and shared. Missing or incompatible art keeps the stock mesh, even if a stale import
remains in an editor workspace.
Verify the default and variant with `--headless --path . --script
res://tests/farmhouse_shutter_variant_test.gd` under `FIELD_PORTABLE=1`,
repeating with `-- --farmhouse-shutter-variant`.

The original-derived Blender authoring file is
assets/source/blender/buildings/farmhouse_shutter_variant/. The runtime
asset's SHA-256 is 21d19d34309f50e94ce55be7228c49b410d72bf5f7c93513fee34a091248f8cf.
The final muted board finish adds no texture asset or binding and leaves
all ten original apertures, glass, jambs, hinges and door alone.
