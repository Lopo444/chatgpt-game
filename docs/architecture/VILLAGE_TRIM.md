# Portable village doorway and window trim

The brick and legacy cottage shells now have literal exterior cutouts for two doors and ten windows. The reusable Blender kit adds dressed limestone jambs and lintels, recessed wood doors and sash, sloped sill/drip and steps, and braced timber hoods. Earlier flat cottage, imported field-house and industrial prefabs, authored plaster farmhouse and timber barn remain separate.

## Integration and cost

- Doorway prototype: 874 triangles. Window prototype: 268 triangles. The assembled cottage is 4,846 triangles (including the previous roof, shutters and plinth) and is one surface. Geometry is assembled once per style, then reused by the normal generated lots.
- All stone and wood use one original, mipmapped 1024×1024 atlas embedded in the GLB and packed into the editable Blender source. The kit uses the existing masonry weather and fracture shader and the existing reflective glass response; there is no additional per-house material surface. Retained shutters use the same wood finish and one subtle board seam.
- Opaque wall planes meet at existing corners; no intersecting wall patch caps. Recessed glass is single-sided authored geometry rather than a stack of closed glass cubes. Reference wall remains ±4 m in X/Z. Tested first opaque/fixture hits at approximately +3.867 m on the door and +3.839 m on the window against +4.0 m on the wall.
- The building collision box, placement, route, cover, and garrison sockets are unchanged. The geometry cutouts are visual, not a change to building enterability.

## Rebuild and verify

```powershell
blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_village_trim.py -- "<repo>" "<review-output>" authored
godot --headless --path . --script res://tests/village_trim_test.gd
godot --headless --path . --script res://tests/plaster_farmhouse_test.gd
godot --headless --path . --script res://tests/first_battle_test.gd
```

Use `baseline` instead of `authored` for the matching 1080p pre-change eye, RTS and detail cameras. A/B previews are CPU Blender visualizations with the bundled brick and tile swatches. They are not Godot screenshots or GPU frame-rate evidence.
