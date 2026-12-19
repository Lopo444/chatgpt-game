# Rural depot loading bay

The portable `field_depot` prefab now uses a recessed closed loading bay on both opposing ends. Pressed steel door leaves share an overhead rail with mounting brackets, hangers and end stops. A central latch keeps the door visibly closed; a shallow concrete dock edge and subdued worn jamb guards anchor the opening. Original clerestory window silhouettes stay in place, with muted blue-gray panes and darker frames.

## Engine contract

- The procedural fallback route and manifest are unchanged: `_structure()` chooses the existing `field_depot` prefab where appropriate. Its scene now points at the shared authored visual; the scene hierarchy, entrances, openings, cover, capacity and reference scale remain unchanged.
- This is a visual replacement on the portable/standalone depot path. Maps using a separate regional overlay keep their existing visual route.
- The closed visual still supports the game's existing abstract garrison interactions. No new walkable opening, collider, navigation, route, prefab, or shadow node was added.
- 3,980 triangles for the full shell versus 4,452 before, with one shared mesh/material and one original 1024×1024 mipmapped atlas. The two actual shallow recesses replace the old flat furniture across the wall; unnecessary hidden faces on repeated roof creases, cladding ribs and glass were removed. The existing standard-material fracture path still passes the atlas to its facade shader per instance; the old optional private masonry override is not applied to the newly textured mesh.
- Model sources and atlas are packed in the editable `.blend`. No new third-party texture dependency.

## Rebuild and verify

```powershell
blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_loading_depot.py -- "<repo>" "<review-output>" authored
godot --headless --path . --script res://tests/loading_depot_test.gd
godot --headless --path . --script res://tests/first_battle_test.gd
```

Use `baseline` instead of `authored` for the matching 1080p eye, RTS and detail views of the original portable model. These are CPU Blender references, not gameplay screenshots or a live FPS benchmark.
