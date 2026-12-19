# MERIDIAN Phase 6H | Regional battlefields

The playable tactical scene now uses district revision 2 for new coordinated battles. Map extents are unchanged. The 300-actor case remains slower than the recorded Phase 6G reference. See the timings and limitations below.

Local Windows validation used Godot 4.4.1 stable, an RTX 4070 and driver 621.47. Work began on a clean `feature/environment-phase6h` at `ed41d3a`. No push, downloaded assets, source model edits or stash changes.

## Local checkpoints

| Checkpoint | Change |
|---|---|
| A · `80a7492` | Regional elevation, road grading, versioned live and historical layouts |
| B · `66bbbe7` | Connected settlement graph, frontage lots, planting and deep crater navigation |
| C · `0d04a8e` | Parcel yards, roof and ground materials, atmospheric lighting and quality settings |
| D · `9a7c37a` | Regional replay tests, camera driver, compact-map socket preservation, backdrop and targeted cost adjustments |

## What changes in play

- The existing generator sends size, climate, region identity, tags and density settings to the district and terrain services. The optional Bavaria and Ukraine extracts still supply roads, land use, water and footprint candidates. Their elevations, unmapped land and architecture are procedural approximations. Other districts use generated plans. There is no new geographic dataset.
- Broad contour noise, warped by a separate drainage band, shapes ridges and low corridors. The steppe profile has shallower relief, longer parcels and straighter approaches. The Bavarian profile favors rolling terrain, tighter lots and more plaster homes. Forest, snow, desert and urban settings affect land use, density, architecture or relief. A road projection limits cut and fill, then blends shoulders and shallow drainage back into the terrain. Foundation pads temper slopes. Surface vertices, collision, navigation, unit placement and refined impact patches share triangle interpolation.
- On generated plans, slope-scored hubs share exact road endpoints. Through roads link the two deployment ends and cross the village. Side roads reach farm areas. Road-facing plots use distance to the hubs, class of road, frontage and setbacks. The imported districts retain their source geometry and reject isolated or unsuitable lots. Horizontal footprint tests exclude conflicts even at different elevations. Existing home, barn, industrial and apartment kits retain garrisons and fracture handling.
- Woodland density, crop boundaries, orchard groups, planting gaps and access paths guide placement. Garden hedges and roadside shrubs use shared batches. Collision and concealment still use the indexed tactical trees. The existing detail and far meshes, simplified shadows and local disturbance cells remain in service.
- Regional ground shading varies sampling scale, rotates blended normals, limits fine detail with distance and aligns crop rows to field orientation. Pavement uses matching color and normal coordinates, varied roughness and wear. Brick, concrete and tile use nonmetallic surfaces, tinted roof finishes and weather response. The existing landscape node controls sun, precipitation, wind, wetness, snow and visibility. World-space gusts, local flutter and backlighting share the same foliage material. Clear-weather visual haze was reduced without changing the sensor extinction model.

## Running the scene

Use the project's regular Godot executable in the repository. Pass the rendering method before the scene and game options after `--`. For example, with Godot on PATH, run the following command.

```powershell
godot --path . --rendering-method forward_plus res://scenes/tactical/rts_demo.tscn -- --sector=bavaria --quality=high
```

| Profile | Options and cost controls |
|---|---|
| Performance | `--quality=performance` uses 118 m shadows, 104 m detailed fir batches, lower grass density, two splits and simpler shading. Compatibility supported. |
| Balanced | Default or `--quality=balanced`. Uses 175 m shadows, 178 m fir detail, secondary terrain sampling and foliage flutter. Forward+ adds four splits, 2× MSAA and SSAO. Compatibility uses two splits. |
| High Fidelity | `--quality=high` with Forward+ adds 264 m shadows, 226 m fir detail, 4× MSAA, wider SSAO, fine ground normals, denser local cover, shrub shadows and weather-dependent volumes. Compatibility falls back to Balanced rendering costs. |

Presets are launch options. No menu or new settings owner was added. No SDFGI, SSIL, SSR or parallax pass was enabled. The high profile was inspected visually and has no separate timing claim.

## Evidence and validation

The local gallery at `C:\workspace\FieldDelivery6H\gallery.html` contains 21 full-resolution frames. The first 15 use a staged infantry camera, RTS camera and wider view in the live game with the HUD hidden. The final six show campaign controls with the HUD visible. The direct control run used routed input and redirected its output folder to protect previous captures. No physical keyboard or mouse test was performed.

| Capture | Seed | Buildings | Trees | Renderer |
|---|---:|---:|---:|---|
| Bavaria | 442217 | 143 | 6,838 | Forward+ High |
| Ukraine | 86277 | 185 | 5,928 | Forward+ High |
| Mixed woodland | 64402 | 146 | 8,308 | Forward+ High |
| Winter | 20301 | 178 | 5,113 | Compatibility Balanced |
| Arid | 33803 | 104 | 851 | Compatibility Balanced |

Capture reproduction uses `tools/regional_capture.gd` with `MERIDIAN_CAPTURES` set to a local directory. Pass `-- --quality=high --weather=clear --hour=15.4 bavaria ukraine woodland` on Forward+ or `-- --quality=balanced --hour=10.2 arid winter` on Compatibility.

**21 distinct test scripts passed** across the implementation and targeted retests. The final editor initialization, main scene startup and Git whitespace checks passed. The core test intentionally logs invalid speeds and corrupt slots. An initial editor import logged a dummy texture error. Two subsequent editor startups were clean. An initial OpenGL district test reported texture releases at shutdown. Waiting for actual draw completion before freeing test scenes cleared the errors on both graphical reruns. Local logs are under `C:\workspace\FieldDelivery6H`.

- **District, landscape and regional district.** Generated and imported routes reached all three objectives and the opposite deployment for infantry and vehicles. Graph traversal reached all hubs on generated samples. At the default test seed the 1 km, 2 km, Bavaria and Ukraine plans had 223, 223, 129 and 185 buildings. All reported zero road conflicts, overlaps, fully blocked entrances, water deployments and trees on roads. Both generator positions and graphical MultiMesh transforms were checked. An initial headless check read identity transforms from the dummy renderer. The test now checks source positions everywhere and also checks transforms with graphics active.
- **Regional repeatability.** On 480 m procedural profiles, seed 442217 yielded Bavaria layout hash 2819999035 and 7.96 m of relief versus Ukraine hash 2768481630 and 2.09 m. Repeats matched heights, roads, lots, objectives and trunks. Seed 442218 changed Ukraine to 3730454871. Portable Performance and detailed Balanced reproduced the same signatures. The local extracts are separate source inputs.
- **Deformation, damaged site, concurrent, engagement, command and core framework.** The test ray differed from the crater floor by under 0.00001 m. Infantry crossed it. Repeated impacts blocked vehicles, including when the depth cap flattened the center. Ordered impacts, damaged structure, rubble, a felled tree and concealment survived strategic return and disk reload. Concurrent battles, reinforcement waves, withdrawal and mid-withdrawal reload passed.
- **Field visual, field play, field quality, combat, operations field, vehicle, fire control, atmosphere and direct control.** These exercised building sockets, collapse, deployment, purchases, projectile contacts, AI, visibility, squad orders, FPS, ADS and vehicle possession. The compact maps retain the original authored marker scene behind their detailed shell.
- **Footwork, skin stability and motion.** The shared fixture finds a clear soil lane on the new map. The crater traversal produced 70 locked samples and a peak gap of 0.0161 m. Six rigs passed 520 stability samples including LOD and re-entry.

### Save compatibility

The active snapshot and the independent post-withdrawal damage record carry the district revision. Damage records also keep the profile, route and legacy flags alongside the Phase 6F impact version. Earlier unversioned active snapshots take the old pre-district path. Previous stand-alone 6E/F site records default to revision 1. Unsupported revisions and disagreements between embedded and live versions are rejected. A replay of the original 1 km seed 442217 matched Phase 6E's 214 buildings and hash 1626491162. After removing new fields, wall integrity, fallen-tree position and crater height survived reconstruction. The tests cover these formats with generated fixtures. They do not certify every historical campaign or missing source extract.

## Performance

Godot Compatibility, Balanced, 1920 × 1080, VSync disabled, 15 seconds, standard `tests/combat_benchmark.gd` with 88 buildings. The harness buys one vehicle after initialization. Mean and minimum FPS are reciprocals of mean and maximum frame intervals. Peak static memory is Godot's allocator. Process working set includes other resident memory and excludes dedicated GPU memory.

| Initial actors | Mean FPS | Min FPS | p95 ms | Worst ms at seconds | >41.67 ms | Static MiB | Peak working set MiB |
|---|---:|---:|---:|---|---:|---:|---:|
| 72 | 390.49 | 5.77 | 5.761 | 173.351 at 0.173 | 3 | 92.53 | 670.58 |
| 300 initial | 69.04 | 13.16 | 28.937 | 75.966 at 3.872 | 10 | 151.90 | 728.45 |
| 300 after investigation | 69.16 | 11.19 | 29.922 | 89.327 at 0.089 | 7 | 151.87 | 707.89 |

The 72 case recorded 341 shots and 70 of 73 alive. The longest interval was the very first measured frame, with no terrain rebuild during this run. Its cause is unconfirmed. It was not repeated. The first 300 case averaged 13.7% below Phase 6G's recorded 80.04 FPS. This justified one 300-only repeat after reusing terrain cell indices, reserving double-sided shrub shadows for High Fidelity and returning Balanced shadows to 175 m. Average FPS barely changed, slow frames fell from ten to seven, and p95 and worst time increased. Both 300 runs ended with 296 of 301 alive and four deformations. The second recorded 641 shots and a 16.39 ms peak terrain rebuild. The 72 timing predates the adjustments. No 150-actor run was performed.

The 72-actor average was 4.7% below the Phase 6G reference of 409.79 FPS. These are single-run comparisons. The new road layout changes combat workloads, so the difference cannot be assigned solely to rendering. No other populations or separate peak-throughput sweeps were run.

## Limits and next priorities

The sample set does not guarantee every seed. Long lanes and field edges still show some repeated textures, similar building silhouettes and visible batch changes. Service roads can end abruptly at the playable boundary. Imported land masks and road fragments are used as supplied. Height profiles do not reconstruct surveyed topography. Shallow ditches can disappear at coarse mesh spacing. Dense snow reduces long-range RTS contrast. Two live campaign fields registered about 1.07 GiB of additional Godot static memory in the concurrent test.

The following recommendations are ranked and unimplemented.

| Rank | Evidence and expected benefit | Technical approach and dependency | Complexity and risk |
|---|---|---|---|
| 1 · High | **Measured** 300-actor slowdown and opening stalls. Improve frame pacing during command and possession. | Add targeted timing around first draws, visibility queries and height sampling in `combat_benchmark.gd`, `field_intel.gd` and `terrain_services.gd`. Requires matched camera paths and stable actor traces. | Medium. Profiling overhead and changing combat activity can confound attribution. |
| 2 · High | **Measured** concurrent memory cost. Reduce pressure when several battles are live. | Profile retained surface arrays, impact tiles and collision meshes in `impact_grid.gd` and `campaign_field.gd`. Requires allocation traces and concurrent reload tests. | High. Sharing mutable terrain could transfer damage between sites. |
| 3 · Medium | **Observed** repetitive roofs and abrupt road endings. Improve recognition of individual settlements and distant routes. | Add regional kit variants and visual continuations in `village_house.gd` and `field_backdrop.gd`. Requires approved assets, stable sockets and fracture masks. | Medium. Silhouettes may diverge from collision or imply traversable space. |
| 4 · Medium | **Hypothesis** that measured regional elevations would improve landmark fidelity. | Evaluate licensed elevation tiles behind the existing sampler in `regional_relief.gd` and `district.gd`. Requires coordinate transforms, pinned source revisions and a new save compatibility test. | High. Source gaps, licensing, seams and changed grades could affect old routes. |
