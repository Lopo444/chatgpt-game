# Terrain-fit rural dwellings

Two additional authored exteriors use already-accepted portable brick-cottage lots. **Stone croft** is a single-storey limewashed dwelling with a squat offset ridge, low stone footing and broad single-light glazing. **Village cross-gable** is a two-storey fired-brick village house with an asymmetrical front gable, real intersecting roof valleys and tall divided sashes. Both faces retain opposed centered doors with stone thresholds resting on grade. These exteriors are not walkable interiors; the existing building collision and garrison interaction continue unchanged.

| Family | Reference width × depth | Geometry | Safe existing lot dimensions |
| --- | --- | --- | --- |
| Stone croft | 6.50 × 6.00 m | 1,260 triangles | width 6.10–7.25 m, depth 5.70–6.78 m, height ≥5.04 m |
| Village cross-gable | 7.85 × 7.15 m | 2,592 triangles | width 7.35–8.85 m, depth 6.60–8.45 m, height ≥6.15 m |

Selection does not add or reroll lots. It is a pure visual fit for the portable brick-cottage path. Ineligible, too-low, and private regional shells continue to use their original architecture. The earlier facade layout's stable source recipe remains on the instance for diagnostics. Both `--rural-facades-off` and `--rural-dwelling-fits-off` preserve the previous route, with the latter leaving the rest of the facade/roof catalog active.

A cache rounds width/depth down, in 0.20 m bins from each family's minimum. The resulting mesh stays inside the existing collider. Two stretch zones move only blank wall spans between the rigid fixture islands; doors and adjacent surrounds, outer casements, side windows and all heights retain the authored dimensions. One cached mesh and one material per cottage are reused between matching bins. Both authored parts share the same packed 1024 × 1024 mipmapped albedo, reusing the existing plaster art and the project's Poly Haven CC0 brick, slate and aggregate source swatches. No private scan is required.

- Editable: `assets/source/blender/buildings/bld_rural_dwelling_sizes_v01.blend`
- Runtime: `assets/models/buildings/bld_rural_dwelling_sizes_v01.glb`
- Rebuild: `blender -b --factory-startup --threads 2 --python-exit-code 1 --python tools/build_rural_dwelling_sizes.py -- <repo> <preview-dir>`
- Verify: import headlessly; run `godot --headless --path . --script res://tests/rural_dwelling_fit_test.gd -- --rural-dwelling-fits-off`, then the same script without the flag. The fixture compares the actual Quick/campaign building layout, garrisons, cover, collision, terrain, objectives and source facade choices. It additionally tests six safe fit sizes, original fixture dimensions, grade-contact threshold geometry, and the physical closure at every front and rear opening head and both offset-ridge croft gables.
- Matched previews are 1080p CPU Blender views of actual Godot-exported meshes at requested trial lot sizes of 6.52 × 6.14 m and 7.96 × 7.34 m. The first is shown in a 6.50 × 6.10 visual bin and the second in a 7.95 × 7.20 visual bin. Existing shader materials in the old before images are approximated; the new model uses its real packed texture.

The medium plinth is intentionally shallow. Its neutral-plane and ray checks confirm grade contact; inspect banked terrain in a later graphical pass before adjusting this visual detail.
