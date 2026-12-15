# Blender to Godot Pipeline

1. Model in meters, apply transforms, negative Z forward, origin at ground center.
2. Separate moving parts: body, turret, gun, wheels/tracks, doors.
3. Use glTF 2.0/GLB. Keep material names stable and textures external when iteration matters.
4. Import into Godot and wrap the imported scene in a project-owned `.tscn`.
5. Add required sockets from the asset standard. Do not put authoritative gameplay logic in the imported scene.
6. Register the scene in `data/assets/asset_manifest.json` and the unit/building definition.
7. Run `tools/validate_assets.ps1` and headless project validation.
8. Profile LODs, material count, triangle count, animation cost and texture memory.

Suggested starting budgets, subject to testing: infantry 10k–35k triangles LOD0, ordinary vehicles 30k–100k, hero aircraft 80k–180k, small buildings 10k–60k. Use lower LODs aggressively because RTS camera distance limits visible detail.
