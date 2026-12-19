# Kitchen proving ground (version 1)

This opt-in tests cottage kitchen art in Meridian's renderer, not a playable
building. It is not wired into Quick Battle, campaign saves, menus, or
generation. It selects the exact existing California campaign benchmark
parcel, GeneratedBuilding_70 (sector seed 1735689600), and uses its production
terrain, material, lighting, weather and lot transforms. No parcel fallback.

The Grade C GLB is an original visual-only 2,968-triangle mesh with baked
color, embedded atlas and vertex colors. The review uses the actual yard; its
99-vertex survey strip is retained as data, never drawn twice. The detached
fixture's collision layers are disabled and the original generated solid
collider remains active. The doorway camera and cutaway do not establish
live traversal, garrison, possession, or saving. The cutaway removes upper
and foreground triangles from a temporary preview mesh only.

## Run on Windows with Godot 4.4.1

Import the test checkout once, then run its guarded launcher. Without
-Capture it checks geometry, placement, clear and overcast headlessly.

    .\tools\run_asset_proving_ground_windows.ps1 -GodotExe <console_exe> -OutputDirectory <outside_checkout> -Assets kitchen

With -Capture in an authorized setup, the launcher checks the separate
right-hand display and monitors foreground focus. The scene requires a
small native and engine no-focus window. It writes this exact 1080p pair
per weather to isolated user data:

- meridian_proving_ground_v1_kitchen_<weather>_eye_environment_only.png
- meridian_proving_ground_v1_kitchen_<weather>_cutaway_environment_only.png

No soldier is resolved or instantiated by default. For an explicitly
requested local-only figure, add -DetailedKitchenScale. The installed
detailed body model is used with its equipment mesh hidden. The diagnostic
refuses to run if the asset is absent or cannot be posed; it does not
substitute a stand-in. Those files end in _detailed_user_only. Do not
send them to external vision services or publish them without verified
licensing. No detailed infantry assets are included here.

For the disabled check, invoke
godot --headless --path . --script res://tools/kitchen_proving_ground.gd
without user arguments. Add -- --kitchen-proving-ground-v1 for headless
review. A headless process rejects --capture. California only; no Quick
room or universal fit is claimed.

## Provenance

The pinned file is assets/review_fixtures/kitchen/cottage_kitchen_grade_c.glb
(SHA-256 7260f6cfd42422fda2d2d48eb4048506aa63620d73afbf7bf678db2c08296ff0).
It lives under .gdignore and the review reads the raw GLB after hashing.
The mesh is original; its atlas uses procedural tint and three retained
[Poly Haven CC0 inputs](https://polyhaven.com/license):
[White Plaster Rough 01](https://polyhaven.com/a/white_plaster_rough_01) by Rob
Tuytel, [Mixed Brick Wall](https://polyhaven.com/a/mixed_brick_wall) by
Dimitrios Savva, [Weathered Planks](https://polyhaven.com/a/weathered_planks)
by Dimitrios Savva and Dario Barresi. The Grade C slate is authored; no rusty iron scan, external model, or private asset is packed in the GLB.

The adjacent cottage_kitchen_grade_c.blend contains the clean, editable mesh,
one opaque material, and one packed 1024 color atlas, not the preview set or
any soldier. Re-exporting it in Blender 5.3.1 matches the pinned GLB's decoded
vertex, normal, UV, color, index and embedded texture data exactly; container
metadata may differ. The slot is visual-only in this scene; see
[the independent capsule handoff diagnostic](WALKIN_HANDOFF_DIAGNOSTIC.md).

Matched clear and overcast checks on a GeForce RTX 3070 retained the existing
scene lighting. The real opening lights the counter and the material grade
makes shadowed tiles easier to distinguish without extra lights or changing the
atlas layout. Directional shadow banding remains under real lighting, not
baked into the material; disabling shadows in an isolated test removed it.

The masonry scale revision retargets only ten vertical skirting/plinth faces
to 1.15–1.54 m repeats. The original 1K atlas bytes and covered geometry are
unchanged. Alternating mirrored U joins share edge texels, with a 17 px atlas
inset. This changes 20 target triangles into 72 coplanar panels, leaving
2,896 triangles unchanged (52 added total). Hearth and all openings stay
intact; no new texture, render surface, light, collision or gameplay feature.
