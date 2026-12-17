# Tactical world • Phase 5 engineering review

December 17, 2026 • second workstation • RTX 4070, Godot 4.4.1

**Partial milestone.** Start the standalone tactical scene and use the pre-deployment selector or append `-- --sector=ukraine`. Standalone defaults to sector. Campaign scale stays compact. Older saves use the legacy layout path. Keep private data with saves that depend on it. A missing geographic extract substitutes a seeded map, so verify the pack before resuming.

## World generation

The local, sector, region and theater keys represent squares 1, 2, 4 and 8 km across. The latter two are experiments. Terrain is still one bounded mesh with up to 384 divisions per side. The navigation grid also caps at 384, so a theater cell can exceed 20 m. Trees batch in 128 m groups. Camera travel and zoom, minimap, route costs and deployment now use the larger field. Long marches and sparsity limit the large maps.

A deterministic plan shares road and water masks across material shading and movement. Spatial bins restrict road clearance checks. Synthetic roads use offset grids and connecting routes. The generator rejects occupied footprints and road conflicts, angles buildings to the layout and adds short access paths. Houses have pitched roofs with rotated entrances and damage geometry. Noise supplies terrain relief, with slope normals and clustered vegetation. Road material blends stone, asphalt, roughness, markings and shoulder masks. The masks are rasterized, so thin streams can stair-step and crossings use road priority. Road ends, repeated houses, patterned ground, sparse yards and uncovered terrain are still visible.

### Private geographic samples

© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) via [Geofabrik](https://download.geofabrik.de/europe.html), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Each window covers 2 × 2 km. Coordinates below are longitude then latitude. East is +X and south is +Z. The JSON retains source hashes, bounds and meter origins.

| Extract dated Dec 16 | Projected origin | SW to NE approximate bounds | Road ways / footprints / land use / water | Built |
|---|---|---|---|---|
| Bayern | EPSG 32632 • 584189, 5456670 | 10.143055,49.248144 to 10.170955,49.265855 | 160 / 532 / 26 / 13 | 216 |
| Ukraine | EPSG 32635 • 302006, 5512450 | 24.239032,49.722618 to 24.265738,49.741244 | 78 / 516 / 25 / 3 | 240 |

The offline PowerShell reader handles sorted Geofabrik PBF dense nodes and ways. Python projection uses pyproj and Shapely. Run from the project with raw data outside Git.

```powershell
pwsh -File tools/window_osm.ps1 C:\GameGeography\bayern-261216.osm.pbf 10.157 49.257 ../de5.ndjson
python tools/project_osm.py C:\GameGeography\bayern-261216.osm.pbf ../de5.ndjson bavaria 10.157 49.257
pwsh -File tools/window_osm.ps1 ../ukraine-261216.osm.pbf 24.23 49.735 ../ua5.ndjson
python tools/project_osm.py ../ukraine-261216.osm.pbf ../ua5.ndjson ukraine 24.23 49.735
```

Road centerlines and simplified building orientations come from mapped features. Estimated widths, heights, rectangular envelopes, foliage and elevation are synthetic. No DEM, full relations, grade-separated network, hydrological simulation, true bridge structures or streaming. Rebuilds should use a scratch checkout to preserve verified extracts.

Wide district test on the fixture seed found 214, 240, 340 and 340 buildings in size order. All six maps had zero detected footprint overlaps, road conflicts, fully blocked sites, impassable unit spawns or sampled canopy centers on roads. Repeating sector gave identical layout. Infantry and vehicle routes were nonempty. These checks do not prove every doorway is reachable, all canopy batches were visited or every path reaches the exact goal.

## Rendering and shadows

Alpha-cutout foliage with fine edges and moving directional cascades is a plausible shimmer source. Visible foliage now casts through opaque simplified crown proxies. The directional light uses two blended splits, 175 m range, bias 0.065 and normal bias 1.25. Reduced haze preserves overhead contrast. The existing overcast lighting and private materials remain in use. Alternative HDRIs were not benchmarked.

The Bavaria shadow survey compared default light settings and alpha casting with the new configuration over the same grove. Across 57,600 pixels sampled every four pixels, neither stationary pair changed by more than 0.08 luminance. A 1.5 cm lateral shift changed 317 samples with alpha and 262 with proxies. This includes parallax and changes multiple settings together. It does not establish that shimmer is gone. Shadow fade, proxy silhouette mismatch, canopy edges and a conspicuous diagonal shading boundary in the Forward+ town view need more work.

Compatibility remains default. Forward+ Bavaria averaged 534.2 / 266.7 FPS at 1080p / 1440p with p95 2.38 / 5.83 ms and video memory 605 / 652 MiB. Compatibility used 398 / 409 MiB. Forward+ compact 300 yielded about 181 FPS, p95 10.72 ms but a 587 ms worst frame. Short windows and different visible content prevent a universal ranking.

## Combat

Service rifles and sidearms show shots 1, 6, 11 and so on. Warm traveling streaks use nominal 0.8, 1.5 or 2.6 m lengths capped at 24% of the shot and a 96-tracer pool limit. The weapon presentation still supplies muzzle origin and existing flash behavior. Confirmed manual obstacle hits emit a nearby puff and chip. Large blasts add eight outward dust plumes to the existing flash, debris and rising smoke. Damage, cooldown and hit resolution remain separate. No ballistic flight solver, new muzzle system or comprehensive material-specific impacts. No isolated effect cost measurement.

## Measurements

Phase 4 figures are archived same-machine results. Startup and regression checks were repeated before edits. No fresh pre-edit performance run was recovered. Compact cases use the existing huge fixture. Results cover the main changes, with the small impact and plume additions included in the separate 2 km run. The latter overlapped background validation and capture work. No controlled causal speedup is claimed.

| Actors and scene | Earlier FPS / p95 ms | Phase 5 FPS / p95 ms | Peak process MiB |
|---|---|---|---|
| 72 standard | 318.05 / 4.61 | 428.92 / 3.52 | 522 |
| 150 mixed | 150.33 / 15.62 | 186.76 / 9.08 | 478 |
| 300 compact | 127.50 / 17.45 | 146.58 / 15.71 | 536 |
| 300 sector, 1080p | — | 148.09 / 14.72 | unmeasured |

Sector ran 60 seconds with 240 structures and 1,187 shots. Godot reported 260 MiB static and 253 MiB textures. Worst frame 40.17 ms. The benchmark concentrates troops, so it does not establish end-to-end campaign or sustained cross-map performance. Motion, collision, visual updates and drawing thousands of objects remain expensive.

### Camera survey

Compatibility, uncapped, 15 warm-up then 100 moving frames with battlefield logic paused. Values are from maps5.log and review5.log. Setup measures scene attachment including generation, excluding resource preload, editor import and time to first interactive frame. Memory is Godot static / video at 1440p in MiB. Short captures vary with visibility, shader warm-up and other activity.

| Map | Setup / generation ms | Vehicle route ms | 1080p FPS / p95 ms | 1440p FPS / p95 ms | Memory |
|---|---|---|---|---|---|
| Local | 1576 / 612 | 1.91 | 157 / 9.79 | 133 / 10.46 | 103 / 376 |
| Sector | 1886 / 889 | 2.12 | 341 / 4.86 | 265 / 5.32 | 215 / 412 |
| Region | 2553 / 1514 | 7.03 | 658 / 2.41 | 477 / 2.72 | 279 / 457 |
| Theater | 2364 / 1336 | 15.26 | 762 / 2.17 | 545 / 2.44 | 285 / 457 |
| Bavaria | 2064 / 1091 | 9.79 | 310 / 7.62 | 424 / 2.80 | 211 / 409 |
| Ukraine | 1967 / 897 | 8.64 | 447 / 7.87 | 325 / 10.44 | 212 / 409 |

The unusually high large-map rates reflect sparse views. They are unsuitable for estimating combat FPS. The separate first5.log run captures first person and repeats the two geographic views and sector at both sizes.

## Validation and handoff

Both clean staging runs passed two scene launches and 21 regression tests each, detailed and FIELD_PORTABLE=1. These include motion, visual, tactical, concurrent and strategic checks. Baseline passed two launches and 20 tests. Initial headless import logged 29 null-texture diagnostics from the dummy renderer. Subsequent tests and graphical captures succeeded. No exhaustive multi-seed, long-duration, alternate-PC or geographic save migration certification.

Branch feature/tactical-world-phase5 starts at e6e5a21. Local commits 8477264 implement world, HUD, rendering and effects, 58c6537 introduces the installer, 4db4311 fixes staging and pins the package, and c200e47 extends measurement tools. Later documentation does not change runtime dependencies. See changed-files.txt for exact paths and commits.txt for history. No push or merge. Owner handles synchronization as described in phase5_install.md. Primary PC untouched.

Private folder C:\workspace\FieldDelivery5 contains Phase5.zip, SHA-256 04f936b1050f8000513bd3e29637fecdecaccd6ff791eeb479ba2a120d420354, manifest, launch instructions, screenshots and logs. Keep original FieldPack.zip and Phase4.zip. The installer verifies dependencies against committed source with line-ending normalization, stages on the same volume and rejects changed content. Fresh archive install, existing Phase 4 upgrade, post-import verification and rejection of altered Ukraine JSON were exercised. No raw PBF or private assets committed.
