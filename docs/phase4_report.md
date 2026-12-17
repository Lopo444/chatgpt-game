# Phase 4 · Tactical presentation and transfer

## Delivery and scope

Tested locally on the RTX 4070 PC with Blender 5.3.1 and Godot 4.4.1 OpenGL Compatibility. No main-PC access, reference game access, remote push, gameplay branch merge or asset publication. Private files and reports are under C:\workspace\FieldDelivery4. Use [phase4_install.md](phase4_install.md) for exact commands and rollback.

- Phase4.zip contains 893,371 bytes. SHA-256 is a188e640c4d9792acfe621461407acf359005115a82ea816fbf7b7a7ffcac1a6.
- A clean project needs the original C:\workspace\FieldDelivery\FieldPack.zip, SHA-256 1e8d76ccc22bbe4c3eb2085724aacbca2102f54e6491926360bab7f2147bbc8e. A verified existing installation can use just the update.
- The 867,853-byte motions.res shares one library across operators. No additional GLB, texture or scene duplication. The manifest pins all 463 base files, 24 source hashes, the new resource, tracked binary dependencies and Git source blobs from 60b4fef05ac9ef8485cf84b83e4bb79be9f54ced. Normalize text line endings only. A changed base import sidecar can stop installation. Preserve the old installation outside the project and use the verified base ZIP in that case.
- The local branch feature/asset-phase4 starts at fe9a763. Commits 2f0cc8a (operator, viewmodel and vehicles), a1e9f3c (structures, atmosphere, tests and captures), 60b4fef (transfer scripts and guide) plus this report. Removed the inherited upstream to protect feature/game-foundation-v2. Publish explicitly with the guide's command when ready. No raw source archives, private animations or generated imports in Git.

## Infantry

The source inventory contained 35 FBXs. Blender imported 24 selected clips. The source shares Mixamo joint names but differs in armature basis, rest pose and height. tools/motion_source.py samples rest-relative orientation and normalized hip height at 30 Hz. tools/bake_motion.gd reconstructs 24 local rotation tracks plus one vertical hip track using the operator's rest hierarchy. Horizontal hip position stays fixed. No animation drives navigation or consumes ammunition.

| State | Retargeted and connected sources |
|---|---|
| Ready and aiming | Rifle Idle, Rifle Aiming Idle |
| Gait | Walk With Rifle, Rifle Run, Sprint Forward |
| Low stance | Idle Crouching Aiming, Rifle Crouch Walk |
| Prone | Prone Idle, Prone Forward, Crouch To Prone, Prone To Crouch Transition |
| Fire | Firing Rifle, Prone Firing Rifle |
| Reload | Reloading, Reload crouched, Prone Reloading, Reload walking, Reload running |
| Injury and death | Hit Reaction, Rifle Death, Death From The Back, Death From Right, Crouch Death, Prone Death |

operator_motion.gd and field_visual.gd select poses from kit posture, movement speed, possession, targets, successful shots, remaining reload time and real HP loss. Movement blends and changes playback speed. Short transitions bridge prone changes. Reload time is resynchronized after movement or stance changes. Death selects posture and supported incoming directions with legacy fall for unspecified standing damage. Rig hand positions guide the existing carbine. The muzzle follows the weapon. A single grip plus fixed orientation is used when the other hand releases during reload. Hand contact, foot planting and sight alignment remain approximate.

Close visible units use blended playback. Beyond 50 and 120 world units manual sampling targets 20 and 8 Hz. Existing visibility notifiers suppress offscreen playback. No new far mesh, physical ragdoll, dedicated crouch firing clip or fully separate upper-body layer. Moving fire retains locomotion and recoil. Nonfatal dedicated hit reaction is standing only. Grenade throw, prone roll, the extra raise and stop transitions and remaining death variants were inventoried but not integrated. Existing four basic clips and portable fallback remain available.

## Vehicles, structures and direct control

- Abrams and Leopard use independent material copies on paired belt surfaces. UV travel follows longitudinal velocity and mesh-specific scale. The hull pitches briefly under acceleration. Existing turret, elevation, shot socket and recoil remain. No separate wheel rotation, differential turning, individual suspension, exhaust system, new wreck mesh or new aircraft rig. Damage smoke now rises and drifts within the existing cap. Dragoon and other support models retain prior rigs.
- carriers.gd eases the existing model from the direction of the carrier on normal unload. Approach, mounted hiding, collision, ability to act and emergency exits remain simulation-owned. No separate boarding or evacuation clips or extra passengers.
- structure_damage.gd reconstructs residential and industrial damage from integrity. Above 65 HP the surface darkens. At 65 and 30 HP a progressively larger irregular corner is cut through the material with charred edges, debris instances and a transient impact. A deterministic shared corner makes restoration reproducible. At zero the existing collapse removes cover, releases occupants, updates navigation and substitutes rubble. Partial openings are cosmetic and cannot be used as a new path or firing port. No per-wall targeting, floor occupancy, indoor furnishings or independent panel physics. Existing entrances, openings and garrison rules remain authoritative.
- The generator filters foliage overlapping building footprints without changing the random sequence or navigation blockers. Added canopy height variation, broader ground color patches, biome fog and adjusted ambient light. Blood settings and prior caps remain unchanged.
- command_mode.gd and weapon_view.gd add the detailed operator's camera-mounted carbine, simple sleeve and glove forms, ready motion, movement sway, suppression, kick and a timed reload tilt. V and I retain existing possession and view switching. The hidden third-person unit still owns all gameplay. The viewmodel is a rifle presentation only. Independent fingers, detachable magazines, weapon-specific viewmodels, wall clearance and precision ADS are unfinished.

## Local benchmarks

Godot tools/run_scale_checks.ps1, VSync disabled. Mean GPU utilization is system-wide NVIDIA sampling including startup. CPU is process CPU seconds divided by wall seconds in core equivalents. Peak memory is sampled working set in MiB. Full data in benchmarks.csv. The main PC was not benchmarked.

| Scenario | Actors | Buildings | FPS | Mean ms | p95 ms | CPU cores | GPU % | Peak MiB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Motion disabled comparison | 300 | 29 | 48.15 | 20.77 | 25.86 | 1.03 | — | 610 |
| Standard | 72 | 30 | 318.05 | 3.14 | 4.61 | 0.67 | 82 | 452 |
| Urban | 72 | 71 | 307.87 | 3.25 | 4.61 | 0.70 | 83 | 458 |
| Mixed | 150 | 30 | 150.33 | 6.65 | 15.62 | 0.88 | 84 | 482 |
| Armor | 150 | 30 | 105.43 | 9.48 | 10.94 | 0.68 | 83 | 487 |
| Infantry | 300 | 29 | 127.50 | 7.84 | 17.45 | 1.03 | 66 | 614 |
| Experimental | 500 | 29 | 37.53 | 26.64 | 42.81 | 1.05 | 34 | 652 |

Standard, 300 and 500 used 1080p. Urban, mixed and armor used 1440p. The comparison was a development run with FIELD_MOTION_OFF=1 before later polish. Other workloads overlapped some runs. The large difference in paused rendering (13.63 vs 3.85 ms) prevents attributing the FPS difference to animation changes. The updated 300 run logged a 256 ms worst frame, 3,112 average draws, about 202 MiB texture memory and 60 simulated seconds. Both 300 runs ended with 461 shots and 273 survivors. Timed visual updates rose from 20.45 to 78.68 ms per simulated second. Total tick work including visual updates rose from 284 to 350 ms per simulated second. The visual timer excludes some engine skinning and rendering. At 500 actors ticks cost about 565 ms per simulated second and p95 exceeded 33 ms. Movement, collision and rendering remain significant. The matrix preceded the final debris, tree exclusion and first-person framing adjustments. The 500 run overlapped graphical capture. Treat all results as development samples.

## Validation

Baseline 19 suites plus two startups passed. Final clean staging from git archive of 60b4fef passed 20 suites plus two startups in detailed and FIELD_PORTABLE=1 modes. tests/motion_test.gd covers library selection, drift, poses, treads, firing, reload accounting, return to RTS, partial damage, save/restore, collapse and death. Existing combat, campaign, scaling and transport tests remained active. tests/field_visual_test.gd checks the expected movement clips for either library.

Verified installation in C:\workspace\clean4 using only the tracked checkout and two archives. Verification passed again after import. Negative fixtures rejected changed code, changed motion data, an incomplete base and an existing conflicting motion file without destroying its sentinel. First headless import logged 29 null texture errors in Godot's dummy renderer. Graphical staging rendered both resolutions without those errors. The game needs a fresh graphical import on the main PC.

42 full-resolution pose and scene images plus eight running simulation captures are in the delivery folder. tools/phase4_capture.gd samples clips at fixed times on the in-game soldier for repeatability. Direct view, vehicle and damage captures use the actual tactical scene with controlled inputs. Additional live captures checked posture and reload selection as physics advanced at both 1920 × 1080 and 2560 × 1440. These checks do not verify every possible pose, camera angle, player input or long-session condition.
