# MERIDIAN Phase 6F • Battlefield damage and visibility

Validated locally on the second Windows PC with Godot 4.4.1 and the RTX 4070. Branch `feature/environment-phase6f` started clean at `5d3c43a`. The existing stash and private assets were preserved. Nothing was pushed.

## What changed

| Local checkpoint | Result |
| --- | --- |
| A • b5c8c7d | Shell profiles refine affected terrain cells. Render triangles, normals, height samples and physics use the same deformed surface. Soil, mud, sand, asphalt, concrete and rock respond differently. |
| B • 5c6a399 | Projectile and sight traces intersect crater rims. Suppressed squads evaluate low cover and an exposed firing stance. Local navigation costs and vehicle grade checks follow the changed ground. |
| C • 669c9ef | A hit selects the breach corner. Surviving supports, a lintel, partial roof loss, blocked access and rubble change collision and cover. Tactical tree clusters can fall, lose concealment and leave obstacles. |
| D • 29cca77 | Seeded fog banks and weather drive Forward+ volumes, Compatibility height and distance fog, and visual range on both teams. Contacts retain historical coordinates as confidence decays. |
| E • this report | Corrected exposed interiors and surface blending after image review. Aligned ruin placement on reload, added splinters, capture tooling, regression assertions and rebuild timing. |

The versioned site record stores ordered impacts, damaged corners, fallen tree IDs and weather alongside prior structure and wreck data. Old hole records are replayed when no impact list is present. Existing procedural layouts remain the foundation. Detailed visuals use the existing private `assets/local_detail` catalog. No new private assets or source archives were added.

## Validation

All 17 relevant test scripts passed. The initial combat check still expected the older −0.85 camera limit. The corrected test exercises both existing ±1.4 limits. Camera code was unchanged. Affected tests passed again after the corrections.

- A previously clear shot hit the new rim at x = 27.432 m. The crater center fell from 0.4902 m to −0.6398 m. The physics ray agreed within 0.00002 m. Infantry crossed the bowl and exited. Repeated hits deepened it and blocked the vehicle cell.
- A campaign intercept survived strategic return, re-entry, disk save and reload. The reloaded site retained the crater, partial collapse, rubble collision and felled tree. Another hit lowered the floor from −0.3984 m to −1.5184 m.
- Detection failed in both directions under dense fog. The last-known contact retained its original coordinates and expired. The Forward+ capture logged nine volumes and a hidden opponent 41 m down the road. Compatibility exercised atmospheric fallback without volumes.
- Remaining coverage included operations, motion, field play, combat, fire control, tactical routing, direct control, strategic input, engagement settlement, concurrent battles, seeded landscapes, vehicles and surfaces.
- Ten inspected PNGs and local logs are in `C:\workspace\FieldDelivery6F`. The capture script staged hits and viewpoints on the generated tactical scene, seed 442217. Views 01–07 and 10 use Compatibility. Views 08–09 use Forward+. The independent tests exercised actual movement, trajectories and campaign state.

## Performance

Two standard 15-second Compatibility runs at 1920 × 1080 with VSync off. Minimum FPS is the reciprocal of the longest frame. Memory is sampled peak process working set. The script buys one extra vehicle.

| Starting actors | Mean FPS | Min FPS | p95 ms | Worst ms / time | Frames over 41.67 ms | Peak MiB | Terrain rebuilds, total / peak ms |
| --- | ---: | ---: | ---: | --- | ---: | ---: | --- |
| 72 | 410.45 | 21.01 | 5.85 | 47.59 at 7.91 s | 1 | 633.1 | 2, 20.83 / 12.05 |
| 300 | 77.35 | 11.43 | 27.43 | 87.46 at 7.86 s | 7 | 709.3 | 5, 98.74 / 35.68 |

**The 72-actor result is raw timing only.** All 73 survived 308 shots and 15.13 simulation seconds. The wrapper rejected the zero-death run as in Phase 6E. The 300-actor run passed with 569 shots and 296 survivors of 301. Mean FPS was 7% below Phase 6E's 83.19 at 300. Rebuild timing covers heightfield, mesh and collision work. It excludes navigation and effects. The logs do not establish the cause of the worst frame. Neither benchmark was repeated.

## Limits

- Each site accepts 256 impacts and 384 felled tactical clusters. Excavation is capped at 2.25 m. Closely spaced impacts can cause frame spikes. The routing grid is coarser than the refined ground.
- Structural loss follows a signed corner and integrity stages. Interior surfaces and rubble use simplified collision. Decorative foliage has no individual tactical identity. Cosmetic fragments expire.
- Compatibility approximates fog without local volume rendering. Sensors sample the shared density model independently of renderer noise. The original minor clipping risk remains at some terrain and object boundaries.

The adjacent local `changed_files.txt` lists all changed paths. The final local checkpoint and working-tree status are recorded in `git_status.txt`.
