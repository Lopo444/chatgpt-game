# Phase 6E | Procedural environments

Local work on the RTX 4070 PC began at `556fc0f` on `feature/environment-phase6e`. The environment implementation is in `3299d0c` and the validation tools are in `87b5f68`. No push or private asset commit was made.

## What changed

- The existing generator uses centered heightfield normals and blends three surfaces per biome by elevation, slope, material height and warped noise. District land use controls field rows, road shoulders and access paths. The shallow heightfield uses planar projection. Collision, roads, objectives and building footprints retain their existing authority.
- Four Blender exports supply grass, ferns, shrub boundaries and near fir stands. Nine 12 m cells bound the moving ground cover. Fir batches switch to the previous conifer mesh at 178 m. Simplified canopy shadows and existing trunk and cover data remain separate from decorative plants.
- Five building recipes share the original lots, collision, socket hierarchy and fracture system. They cover plaster farms, brick homes, barns, apartments and workshops. Seeded sun angle, haze, wind, wetness, local precipitation and snow masks are visual only. After Godot's `--`, use `--weather=clear|overcast|fog|rain|snow` and `--hour=7..18` to preview conditions.
- Forward+ uses four shadow splits, SSAO and MSAA. Compatibility keeps two splits. Both use ACES, sky reflections and distance fog. No new probes, SSIL, volumetrics, water or deformation were added.

## Sources and reproduction

The owner's original archives and attribution remain in `C:\NEW MODELS\Foliage` and `C:\NEW MODELS\More textures`. The ignored `assets/local_detail/land` contains about 122 MiB of source-derived runtime files and a SHA-256 source manifest. These include Grass001 and the named foliage, material and snowy hillside sets. Redistribution rights were not independently established. Keep them local. The separate LFS checkout and the pre-Phase 4 stash are unchanged.

Run `tools/build_land.py` from the project root under Blender 5.3 with auto-execution disabled. Use `--stage --maps --meshes` with Pillow available via LAND_PIL, import in Godot 4.4.1, then use `--sampling` and reimport. Color maps are sRGB. Linear masks contain normal XY, roughness and height. Three close ground maps use 2K, other terrain and building maps use 1K. The registry is `data/tactical/landscape.json`. Set FIELD_PORTABLE=1 for fallback.

## Validation

The baseline campaign intercept opened successfully. The complete foundation suite passed once with 32 scene and test checks including direct control, concurrent battles, persistence, damage, medical care, navigation and fog of war. Both detailed and portable seed tests reproduced the following 1 km districts. Each was generated twice. Both unit classes reached all three objectives and crossed the field.

| Seed | Setting | Buildings | Trees | Layout hash |
|---|---|---:|---:|---:|
| 442217 | Temperate agriculture | 214 | 9,572 | 1626491162 |
| 64402 | Forest village | 240 | 9,354 | 3253201265 |
| 86277 | Urban | 103 apartments and 137 workshops | 2,461 | 2393085098 |

The district checks also reported zero building overlaps, road conflicts, blocked entrances, water spawns or trees on roads. In `C:\workspace\FieldDelivery6E`, open `gallery.html` for paired 2 km sector views and selected Forward+ scene captures. Cameras were staged in the running game with the HUD hidden. Regional captures span the lighting and material adjustments. The final paired views use Compatibility. Remaining limits include occasional terrain clipping, recognizable modular repetition and visible stand transitions. The forest preset has a denser understory but the shared tree cap means it can have fewer trunks than farmland.

## Performance

One standard run per population, Godot 4.4.1 Compatibility at 1920 × 1080, VSync off, 15 seconds, 88 buildings. Minimum is the reciprocal of the longest frame. Peak static memory is Godot's allocator measurement, excluding GPU memory and other process memory.

| Initial actors | Average FPS | Minimum FPS | p95 ms | Worst ms | Frames over 41.67 ms | Peak static MiB | Result |
|---:|---:|---:|---:|---:|---:|---:|---|
| 72 | 420.04 | 21.50 | 5.191 | 46.506 at 7.98 s | 2 | 79.42 | Raw only |
| 300 | 83.19 | 12.26 | 21.248 | 81.555 at 0.082 s | 4 | 129.48 | Passed |

The standard script purchases one extra vehicle. At 72, all 73 survived despite 342 shots and 15.08 simulated seconds. The wrapper rejected the zero-death result before saving working-set samples. The cause is unresolved. The remaining 300 case ran separately with the same wrapper checks and its standard infantry legacy setting. It recorded 437 shots, one death and 686.2 MiB peak working set. See `performance/raw_timings.csv` and both logs. No reruns or 150-actor run were performed.

## Phase 6F interface

Apply sparse per-site deltas through the authoritative elevation sampler. Invalidate affected terrain triangles, neighboring normals, collision, navigation costs and covering vegetation cells together. Persist deltas against the battlefield identity and generator revision. Retain stable building obstacle IDs and use the existing breach, wreck and crater records.
