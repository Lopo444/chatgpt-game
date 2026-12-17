# Phase 2J | Mechanized operations

## Local reference audit

The primary Windows workstation inspected the six installations read-only. The ignored tools/reports/reference_index.csv contains 6,037 candidate paths. Counts include package names, manifests and some sidecars. Topic tags use filename heuristics, so a match alone never establishes behavior. Rebuild locally from the repository root with Python 3.13 and the six installed directory names as arguments after the root path to tools/reference_index.py. The indexer uses the standard library only.

| Title | Entries | Observed locally | Design decision |
| --- | ---: | --- | --- |
| Arma 3 | 1,544 | Read-only directory entries in Addons/soft_f.pbo include 21 P3D and 12 RTM files plus cargo and driver names | Keep animation playback separate from soldier state. No skeleton or clip compatibility established. |
| Broken Arrow | 230 | BrokenArrowManualEBOOK.pdf pages 19, 20 and 23 describe road movement, area fire and transport unloading | Expose separate passenger and finite supply actions. The current actions work at the vehicle's position. |
| Gates of Hell | 2,595 | Unencrypted gamelogic.pak entries include crew roles and set/damage.set. A keyword check of properties.pak found damage, repair and cover terms in properties/armor.ext | Keep troop identity separate from vehicle identity. Dedicated crew roles remain future work. |
| Defilade | 1 | PCK and local Godot extension filenames. Package header did not match a plain Godot pack | No unpacking, no inference about its scripts. Test our own Godot scene directly. |
| Squad | 577 | Manifest_UFSFiles_Win64 lists 335 passenger, 52 resupply and 1,253 crouch filename matches, including Unreal assets | No verified internal gameplay code. Evaluate an original eye camera with RTS handoff. |
| WARNO | 1,090 | Mods/ReadMe identifies the current data template. MAPS.txt maps scenario names to identifiers and modes. The map editor manual, pages 16–17, distinguishes building effects on cover and vehicle paths and describes road layers | Use named scenario metadata for repeatable scale tests. No imported terrain. |

The two manuals describe player or editor behavior. File counts include related resources and are not unique gameplay configurations. Header and keyword checks did not unpack protected data or establish internal algorithms. Other design choices are independent proposals informed by the inventory. No third-party scripts, maps, textures, models or animations transferred. Cross-game licensing and attribution remain unverified. No asset handoff or second computer required. The PDF inspection used pypdf 7.4.1 under the ignored local Godot cache.

## Controls and state

Use the existing Earth campaign and raise a mechanized formation, or purchase a Dragoon or BTR from Armor in the canonical scenario. Select the vehicle and use the command strip.

- N loads nearby eligible friendly infantry in roster order up to capacity. Keep the vehicle near the troops. This is proximity loading, without a rendezvous planner.
- O places passengers near the carrier with clearance checks. If no position is available they stay mounted. Destruction forces evacuation with suppression and damage. The last-resort emergency position is the wreck location.
- M transfers finite rifle reserve rounds to nearby infantry or passengers. The HUD shows remaining cargo separately from the vehicle weapon. Cargo scales with the campaign issue fraction. No strategic ammunition factory, repair depot or return of unused rounds.
- A sufficiently large vehicle hit can damage the sight or drive depending on aspect. P spends one available spare while stationary and under low stress. It clears the drive first, then the sight, without restoring hull HP. Faults and remaining spares persist within the battle.
- V takes control. Drag the right mouse button to look. I switches between trailing and eye views. Click an enemy for assisted fire or fire into the environment. Shift and right-click terrain in vehicle range during live play for a single area shot. Point fire damages intercepted structures. Unit hits still use target selection and shared accuracy rolls.

The carrier ID is a one-based tactical ID on the existing passenger. Zero means dismounted. The original counter stays alive and counted for settlement. Only deployed actors fight, capture, collide, show on the map or receive orders. Restoring a field creates the entire roster before attaching passengers. The validator rejects overcapacity, mixed sides, dead carriers, double booking and excess cargo. The existing compressed campaign counter scale still applies. Seat and cargo values are game abstractions.

New maps exclude building centers and nearby samples from road and water corridors. The clear_routes snapshot flag preserves old seeded generation. A* weights favor roads, exclude water and preserve bridge cells. Collapse rebuilds occupancy with cached terrain costs. Obstacle buckets hold references to mutable obstacles so a destroyed flag takes effect immediately. Moving troops use a separate per-step neighborhood. Sight candidates are bounded to 4096 cached cell pairs.

Guard squads prefer nearby held points. Other squads can take offset approaches. Suppressed AI seeks intact garrisons and abandons failing ones. Vehicles can hold near injured infantry, transfer reserves and unload on contact. No theater planner, independent crew stations, wall-by-wall breach model, dedicated first-person arms or new authored clips. Standing, crouch and prone remain approximate. Animation playback now follows speed.

## Validation on the primary PC

Godot 4.4.1 stable (49a5bc7b6), Compatibility renderer, RTX 3070, NVIDIA 616.56. Run tools/run_foundation_checks.ps1 once normally and once with FIELD_PORTABLE=1. Both returned zero, including 18 suites, main and tactical smoke checks. The combat test also advances 180 seconds by explicit physics callback. This measures logic, not rendered FPS.

Run the non-console Godot binary from the repository root with --path . --disable-vsync --script res://tests/combat_benchmark.gd -- followed by the arguments below. Scripted runs stage close contact, order one additional Dragoon and sample frame_post_draw for 15 seconds (60 with extended). Actor counts are starting counts. Screenshots are excluded from frame timing. CPU seconds, wall seconds and sampled peak working set include loading and captures. Process sampling interval 250 ms.

| Arguments | Actors / buildings | Mean / p95 ms | Peak MiB | CPU / wall s | Orders / routes / visual ms |
| --- | --- | --- | --- | --- | --- |
| normal | 72 / 30 | 7.58 / 8.46 | 465 | 25.59 / 24.80 | 8.18 / 2.96 / 67.95 |
| large | 72 / 30 | 8.10 / 8.82 | 495 | 30.42 / 28.97 | 7.89 / 2.89 / 64.37 |
| dense large | 72 / 71 | 7.15 / 8.15 | 498 | 28.23 / 28.62 | 9.19 / 5.42 / 66.79 |
| armor large | 150 / 29 | 16.44 / 24.09 | 542 | 30.83 / 28.95 | 10.47 / 5.15 / 114.34 |
| infantry extended legacy | 300 / 29 | 107.81 / 141.73 | 588 | 79.08 / 71.36 | 62.07 / 18.85 / 1096.06 |

Large selects 2560 x 1440, otherwise 1920 x 1080. Order times are cumulative script costs including AI routes. They exclude autonomous target scanning. Visual timing covers the animation adapter only. Frame intervals include rendering, without isolated GPU timings. Only normal and large were rerun after component changes. Armor preceded the terrain and sight cache changes. Dense and the second infantry run include them. Legacy preserves the original building layout for comparison. In the initial infantry run 60 seconds of wall time advanced 39.03 simulated seconds at 208.91 ms mean and 223.92 ms p95. The second reached 60 simulated seconds. Several systems changed between runs, so this does not isolate the effect of any single optimization. The 320 actor ceiling is experimental. Profile simulation and rendering separately before raising normal scenario sizes.

Two concurrent detailed fields added 342,513,064 bytes of Godot static memory. Twenty switches took 1.77 ms total. Saving took 13.64 ms, reconstruction 185.48 ms and settlement 0.74 ms. The 90 background physics frames took 1.36 seconds paced, not CPU time. Fallback static delta was 17,327,412 bytes. Hidden physics and scene memory remain substantial.

Follow-up priorities are per-system physics profiling at scale, continuous passenger approach and pickup orders, wall-specific cover, and authored first-person and stance animation. No second-PC package was generated.
