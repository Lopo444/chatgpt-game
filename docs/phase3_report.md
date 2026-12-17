# Asset Phase 3 · Godot 4.4.1

## Handoff

Use only C:\workspace\FieldDelivery\FieldPack.zip (576,910,700 bytes). SHA-256 is 1e8d76ccc22bbe4c3eb2085724aacbca2102f54e6491926360bab7f2147bbc8e. Follow [private_install.md](private_install.md) for the exact commands. The archive contains its own instructions, standalone Python installer, manifest and 463 payload files. Keep both the archive and its contents private. No main-PC access, branch merge, push or publication took place.

The remote feature/military-asset-integration remained at afdf247. Local commits 0a1bbbf (runtime, converter and benchmarks), 3fe710d (packaging and handoff), 25905ff (additional checks) and this report are ready for review. Push the branch yourself, then merge on a review branch based on feature/game-foundation-v2 before installing to D:\workspace\chatgpt-game. Keep the originals, local overrides, generated imports, reports and captures out of Git. Existing project.godot, scenes/main.tscn and unrelated import edits were left out of the commits.

## Private inventory

19 GLBs come from 17 model archives plus three animation inputs. The operator embeds idle, walk, sprint and fall. Blocks 2–4 share one source and use the Git dependency assets/models/buildings/bld_entries_v02.glb. There are 18 wrappers, with spruce instantiated directly. The per-model manifest includes the source archive names and hashes, relative paths, sizes, SHA-256, materials, images, textures, clips, scene references and import-sidecar paths. The payload includes extracted images and sidecars. Owner review was reported. Individual author credits and public redistribution grants remain unverified. No standalone credit text was found at the outer level of the 17 model ZIPs. Keep original source records.

| Group | GLB IDs |
|---|---|
| Field units | abrams, leopard, operator |
| Scenery | block2, block3, block4, spruce |
| Support and visual catalog | dragoon, gazelle, scout, btr82at, btr82at_kornet, buk_m3, f35a, iskander, stryker_shorad, ozelot, s350, s400_radar |

Detailed assets are optional. FIELD_PORTABLE=1 selects tracked defaults and skips private maps. A missing optional catalog visual may be omitted. Dragoon remains wheeled support. No new procurement definitions were introduced. The existing tracked F-22 remains separate.

## Surfaces and battlefield

The converter processed 29 archives and one HDRI from C:\GameTextures. The private surfaces/inventory.json records sources, hashes, channel details and repair information. Run python tools/prepare_surfaces.py C:\GameTextures from the project using Python 3.13 with NumPy, Pillow, OpenEXR and opencv-python-headless in a preparation checkout. Preserve prior overrides before rebuilding. Run Godot import before packaging.

28 tile sets use sRGB JPEG color and linear PNG packed OpenGL normal XY, roughness and inverse metalness. Positive Z is reconstructed. Grass, forest ground, asphalt 02 and brick use 2048 pixels square, the other tiles and RGBA blood use 1024. The linear panorama is 1024 × 512. The forest_leaves_03 normal download contained invalid JSON-like error data. Its replacement uses the displacement gradient. Mipmaps and GPU compression reduce texture cost. Tile scales are visual estimates.

Six biome blends use grass, soil, mud, tracks, forest leaf litter, snow, sand, rock and gravel. Roads vary asphalt and gravel shoulders. Building shaders combine brick, plaster, roofing, corrugated iron and metal with base staining. Detailed façades retain their authored UVs. Damage darkens surfaces and destruction substitutes concrete debris and damaged plaster. Detailed spruce trees remain batched. Procedural trunks can use bark color. Five prepared sets remain spare (concrete_floor_01, concrete_wall_007, container_side, fabric_pattern_05, rusty_painted_metal). The other 23 are referenced conditionally. Terrain height, roads, cover, navigation and campaign rules retain their gameplay ownership.

The HUD saves Off, Reduced (default) or Full locally. Real HP loss drives a short infantry puff, with nearby ground marks for fatalities or Full hits when the decal is available. No wall projection or persistent stains. Terrain sampling places marks but steep slopes can clip. The pool caps effects at 96 including at most 24 marks. Vehicle impacts use an approximate offset toward the shooter. Smoke, dirt and fragments accompany impacts, movement and destruction. Loading old damage suppresses bursts. Presentation has separate randomness. Existing turret, gun elevation, muzzle, recoil and four infantry clips were retained. No new crouch, prone, reload, hit animation, track rig or collision/LOD overhaul. Ground texture repetition and sparse vegetation remain visible at close range.

## Measurements

RTX 4070, OpenGL Compatibility, windowed, VSync off. Each view used 30 warmup and 120 sampled frames. Frame pairs show mean / p95 in ms. Other columns are 1440p Godot estimates in MiB and counts. Material counts represent distinct scene materials. Windows peak working sets sampled during the runs were about 425 MiB detailed and 245 MiB fallback. Concurrent checks can affect timings.

| Mode and view | 1080p | 1440p | Video / texture | Draws | Materials |
|---|---|---|---|---:|---:|
| Detailed deployment | 3.67 / 4.09 | 3.95 / 4.27 | 273 / 157 | 746 | 201 |
| Detailed urban | 1.41 / 3.72 | 1.31 / 2.66 | 274 / 158 | 264 | 246 |
| Detailed forest | 3.58 / 4.03 | 3.93 / 4.24 | 275 / 158 | 278 | 317 |
| Detailed effects | — | 4.08 / 4.52 | 273 / 157 | 817 | 297 |
| Fallback deployment | 0.80 / 1.60 | 0.96 / 2.39 | 41 / 26 | 416 | 19 |
| Fallback urban | 0.85 / 1.36 | 1.04 / 2.34 | 41 / 26 | 217 | 19 |
| Fallback forest | 2.20 / 3.52 | 1.43 / 2.29 | 41 / 26 | 224 | 19 |
| Fallback effects | — | 1.07 / 2.64 | 41 / 26 | 492 | 115 |

72 starting units, up to 1,661 trees and 88 buildings. The 1440p detailed deployment was about 0.12 ms above the earlier reported 3.83 ms. This comparison does not isolate texture cost. Both configurations completed 7,200 fixed steps (120 simulated seconds) with injected destruction bursts every 15 steps, reaching the 96 cap in 11.8 and 11.5 wall seconds respectively. The effects rows measure the subsequent rendered view. This accelerated stress test does not establish sustained live firefight or multi-hour performance.

## Validation

Main and tactical startup plus all 16 regression suites passed with detailed and forced fallback modes and in a clean local staging checkout with integration files overlaid. Coverage includes campaign saves and concurrent restore, registry sockets, asset availability, blood modes, cleanup, shader damage and destruction. Expanded surface checks passed separately in both modes in both directories. The first clean headless import logged 29 null t errors. The second scan logged none. Inspect the first graphical import on the main PC.

The extracted package verified all 463 files after staging import. The final installer also installed into a separate minimal Git dependency fixture, refused a missing entry model and refused a changed Abrams without replacing a sentinel. Payload hashes are strict. Text dependency hashes normalize line endings. The final package was reverified against the imported staging copy. This is local portability evidence only.

Actual gameplay frames were rendered at 1920 × 1080 and 2560 × 1440. Reviewed deployment, armor impact, infantry, warehouse and rubble captures. Terrain, road markings, tree shadows, model silhouettes and HUD were visible. The original tank puff was obscured and was moved toward the shooter before recapture. No claim of exhaustive animation, decal, biome or hardware coverage. Run tools/field_capture.gd for images and tools/detail_benchmark.gd for timings.
