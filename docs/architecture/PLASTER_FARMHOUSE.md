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
