# Tactical material and creek pass

This pass addresses the first graphics-audit tranche: independent material availability, the Portable road baseline, sharper cottage finishes, and a village-to-creek pilot. It does **not** replace the engine or change unit data, terrain elevation, vegetation placement, saves, route weights, water registration, or district layout.

## Material routing

- Terrain chooses its optional regional texture family independently. Existing legacy terrain material pairs or procedural colors remain available if the regional family is incomplete.
- District roads use a bundled asphalt scan and gravel shoulder without private assets. Optional asphalt and shoulder pairs resolve separately. Performance keeps the base colors and skips the new normal texture reads. Asphalt detail fades in wide RTS views.
- Existing procedural cottages select plaster or brick and a clay or slate-colored roof. Wall and roof pairs can each fall back separately. The material distinguishes roof, wall, trim and glass while retaining the old mesh, openings and collision. The old full private shell kit still requires its original full set because shell metadata is used by the simulation; a partial source pack never changes the building hierarchy. Standalone authored structures were not reskinned by this pass.
- Authored plant availability no longer depends on whether roads, walls, or terrain textures exist. The existing portable plant fallback still applies when the plant pack is unavailable.
- Pass `--report-field-materials` after Godot's `--` separator to see which families were selected. `FIELD_PORTABLE=1` is distinct from `--quality=performance` and also bypasses optional geography.

## Creek visuals

A render-only R8 texture stores a soft distance band for the district water course. It uses the same polyline/edge calculations without altering the gameplay raster. Districts without water don't allocate or sample this mask. Wet silt and pebbles are restricted to the bank and the near view. The district stream remains a terrain surface: this pass does not excavate a bed or add reflectance probes, refraction or swimming. The existing standalone river plane uses the same ripple look. Distant and Performance views skip the wave math and close bank scans.

## Shipped sources

All source scans below are [Poly Haven CC0](https://polyhaven.com/license). They were checked against the source inventories or publisher checksums. The shipped baseline is about 3.5 MiB. Diffuse uses 1K asphalt and 512px for other materials. Packed maps store GL normal X/Y, roughness and AO after downsizing. Slate is a color treatment, not an imported slate scan.

| Runtime use | Publisher asset | Author |
| --- | --- | --- |
| Asphalt | [Asphalt 02](https://polyhaven.com/a/asphalt_02) | Rob Tuytel |
| Grass/gravel road transition | [Gravel Road](https://polyhaven.com/a/gravel_road) | Amal Kumar |
| Farmhouse wall | [White Plaster Rough 01](https://polyhaven.com/a/white_plaster_rough_01) | Rob Tuytel |
| Brick house wall | [Mixed Brick Wall](https://polyhaven.com/a/mixed_brick_wall) | Dimitrios Savva |
| Cottage roof | [Clay Roof Tiles](https://polyhaven.com/a/clay_roof_tiles) | Amal Kumar |
| Upper bank | [Brown Mud Rocks 01](https://polyhaven.com/a/brown_mud_rocks_01) | Rob Tuytel |
| Lower bank | [Low Tide Rocks](https://polyhaven.com/a/low_tide_rocks) | Dimitrios Savva |

## Checks

Run Godot 4.4.1 editor import, the main scene, and `tests/field_materials_test.gd`, `tests/landscape_test.gd`, `tests/terrain_transition_test.gd`, `tests/field_visual_test.gd` and `tests/atmosphere_test.gd` through Godot `--headless --path . --script`. The material unit test covers combinations of bundled, missing and available optional maps, as well as the separation of visual water opacity from the binary gameplay mask.

Rendered matching 1080p Bavaria and Ukraine views on RTX 3070 in Compatibility Balanced (clear and rain), Forward+ High, and forced Portable Performance. The latter intentionally uses fallback geography. Natural horizon, biome sky/exposure, building geometry/interiors, and remaining graphics backlog items are later passes.

### Moving-camera spot check

```powershell
& $Godot --path . --resolution 1920x1080 --script res://tools/material_benchmark.gd -- --quality=balanced --weather=clear --hour=11.3
```

Requires the same local Bavaria geography in both checkouts. On RTX 3070, Compatibility Balanced, the baseline and the final pass matched layout signature `356872857`, 143 building sites and reported frame-end draw counts (882 first person, 176 overhead). Representative median intervals were about 2.1 ms in first person and 1.2 ms in overhead views both before and after. Across repeated passes, first-person p95 was variable (roughly 2.6–4.2 ms before, 2.7–4.5 ms after); overhead p95 was about 1.9–2.0 ms before and 1.7–2.0 ms after. Reported texture memory rose about 13 MiB. This test moves the camera along one creek and does not simulate a crowded battle.
