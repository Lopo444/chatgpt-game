# Phase 2K | Tactical simulation at scale

## What runs when

The only tactical scene is res://scenes/tactical/rts_demo.tscn. A standalone field and each campaign host run its own physics clock. The changes do not select combat rules based on camera position, rendering FPS or distance from the viewer.

- Each physics tick advances timers, reloads, suppression, current target engagement and objective capture. Scans still use a staggered per-unit clock. The field rebuilds the actor grid once per physics step. Local movement and threat queries use separate reusable scratch lists. Never keep those lists across queries. Exact range, team and live-state checks follow candidate filtering. Equal-cost contacts use the lower tactical ID.
- At 128 roster entries or more, infantry already in motion can defer one movement update at a time. The next sweep integrates both fixed deltas. The stored pending interval is discarded when a new order supersedes it. Possession, vehicles and large time steps bypass deferral. Effective ongoing infantry movement is typically 30 Hz on the 60 Hz physics clock. A unit can stop for a shot before completing a deferred step. This is a deliberate movement approximation. No interpolated movement is promised.
- Height is sampled on the procedural ground. The open-space shortcut is only for small displacements away from indexed blockers, bridge decks and other capsules. Potential collisions use Godot floating character motion. The index assumes the canonical collider sizes and normal step speeds. When adding new collision bodies or changing radii, update the index and clearance tests. A blocked slide yields for 90–150 ms before retrying. Direct movement bypasses the wait.
- Squad coordination builds a short-lived team and squad lookup on each half-second decision pass. It selects a live leader, shares pressure and contacts and shares objective scoring within a pass. Individual soldiers still test sight, cover and weapon suitability. Cover claims limit crowding within the current cohort. Explicit targets and ongoing player routes are protected during delegation. AI can still issue orders to a formation after its route finishes.
- A* paths are cached by exact start and finish cells in separate infantry and vehicle caches. Lane offsets are applied after lookup. Near-term claims use integer keys. Expiry happens once per reservation slot. A long route now retains its destination past the 36-claim horizon. Reservations remain advisory. A removed blocker only changes cells in its expanded footprint, including overlapping blockers and water checks. Existing routes remain traversable and the next search can use the opening. Full setup clears all caches.
- The hidden host stops per-frame camera, tracer and HUD work, removes active tracers, disables viewport rendering and suspends animation. It keeps live physics and tactical decision logic, including the same AI and damage paths. No second resolver or settlement path exists. Saving includes the decision cohort, tick phase, pending movement, retry, tracked contact and reaction timers. Older snapshots use defaults. Routes and current ammunition remain authoritative. Caches and animation state are transient.
- Selection indicators and team markers share meshes and no longer cast shadows. Repeated idle presentation writes are skipped. The animation player continues the idle clip. A field retains at most 96 tracer meshes, in addition to its existing bounded effect pools. Blood settings and private models are unchanged.

## Repeating the measurements

Run from the project root in normal PowerShell. Use the local Windows graphical binary with the detailed assets installed. Clear FIELD_PORTABLE for a detailed run. Close other GPU workloads. This script launches one scenario at a time.

~~~powershell
$env:GODOT_PATH = (Get-Item .godot/runtime/*console.exe).FullName
pwsh -NoProfile -File tools/run_scale_checks.ps1 -Scenario all
~~~

Use -Scenario large for the one-minute comparison. Use -Baseline with a previous CSV on the same computer to reject slower mean or p95 times above the relative tolerance (default 1.35). Match the map, asset mode, driver and resolution. The thresholds are local smoke alarms, not universal FPS assertions. To re-read an existing timestamped run, pass its common filename prefix with -LogPrefix. Reports are generated under tools/reports and stay outside Git.

The benchmark stages actors and one reinforcement in the actual scene. Fast skips screenshot writes, retaining rendering, graphics, input adapter setup, physics and combat. Remove fast for scripted screen captures. The 300-actor comparison uses legacy structure placement for continuity with 2J. Stress uses 500 actors and raises the cap for that instance only. Urban destroys a building during the measured window. Endurance ends at 180 simulated seconds or earlier if the field settles. An early exit fails the endurance check.

Godot frame_post_draw intervals include script, rendering and scheduling. The field counters measure main-thread wall time, not CPU cycles. Movement includes collision, scans overlap visibility tests, orders include route planning and squad coordination. The route counter covers AI orders only. Visual timing covers the presentation adapter, excluding engine skeleton evaluation. RenderingServer frame setup and draw counts are proxies, not isolated GPU duration. Godot Performance time monitors are sampled, not per-frame deltas. Startup can skew their averages. Use the explicit tick counters for comparison. Process CPU seconds and peak working set include initialization, sampled approximately every 250 ms. Static memory change is net usage, not allocation volume.

Regression checks use tools/run_foundation_checks.ps1 twice, with detailed assets and FIELD_PORTABLE=1. The accelerated combat test calls the field step directly and is distinct from graphical endurance. The concurrent test runs two campaign worlds, changes focus 20 times, checks sleep and restoration, observes 90 paced physics frames, reloads a live pair and checks independent settlement and inventory recovery.

## Measured results on 17 December 2026

Godot 4.4.1 stable 49a5bc7b6, OpenGL Compatibility, NVIDIA RTX 3070, driver 616.56, Windows, VSync off, detailed local assets. The game code at 0d68e5b was measured with the instrumentation in 1ef5d14. Both revisions use the same fast capture setting. Each row is a single run. Differences around one percent should be treated as noise. Initial geometry and orders are fixed, while movement and tactical changes produce different encounters. No results below imply deterministic frame pacing.

| Comparison | Baseline mean / p95 ms | Updated mean / p95 ms | Interpretation |
| --- | --- | --- | --- |
| 72 standard, 1080p | 7.49 / 8.29 | 7.49 / 8.30 | Essentially flat |
| 72 standard, 1440p | 8.04 / 8.75 | 8.02 / 8.78 | Essentially flat |
| 150 vehicle-heavy, 1440p | 15.24 / 16.24 | 15.30 / 16.23 | Essentially flat |
| 300 infantry-heavy, 1080p, 60 s | 107.76 / 143.45 | 25.79 / 31.06 | 76.1% lower mean and 78.3% lower p95, prior to final deck guard |

The 300-actor baseline reproduced the reported slowdown. It delivered 558 frames, 421 shots and 59.32 seconds of simulation in one minute. Initial timing attributed 45.51 s of wall time to field callbacks, including 32.65 s in movement, 20.37 s in collision within movement, 5.88 s in acquisition and 0.46 s in reservation expiry. Sight checks took only 38 ms cumulatively. This justified optimizing movement and broad-phase queries before changing visibility rules. The simulation was CPU constrained in the dense case. Changing resolution on the standard field changed frame time more than script optimization did. This is consistent with a higher rendering share there, without proving GPU saturation.

| 300 actors, incremental experiments | Window | Mean ms | p95 ms | Change from preceding comparable run |
| --- | --- | ---: | ---: | ---: |
| Instrumented original | 15 s | 68.00 | 91.60 | Reference |
| Spatial filtering, reservation indexing and open movement | 15 s | 37.84 | 49.19 | 44.4% lower mean |
| Blocked retry and idle presentation caching | 15 s | 30.01 | 34.93 | 20.7% lower mean |
| Instrumented original | 60 s | 107.76 | 143.45 | Reference |
| Spatial and blocked retry changes combined | 60 s | 29.29 | 34.25 | 72.8% lower mean |
| Squad planning, shared markers, local destruction and tracer reuse | 60 s | 29.19 | 34.38 | 0.3% lower mean, inconclusive |
| Staggered movement integration | 60 s | 25.79 | 31.06 | 11.7% lower mean |

The 60-second cadence run recorded 16.94 s of field callbacks, 9.27 s of movement, 6.34 s of collision, 1.42 s of scanning and 19 ms in reservation cleanup. The marker and squad changes are retained for behavior and resource reuse. They have no demonstrated FPS benefit on their own. The two standard runs and the 150-actor mixed and armor runs used the cadence revision. The last safety pass explicitly includes bridge decks in narrow-phase eligibility, validates saved contact allegiance and adds the benchmark-only 500-actor population override.

The three-minute 300-actor graphical run recorded 7,001 frames, 180.017 simulated seconds, 468 shots, 202 tactical route decisions, 30 losses and 271 survivors including a reinforcement. Mean 25.70 ms, p95 30.77 ms, maximum 50.41 ms. Process working set peaked near 558 MiB. This is an evolving encounter with a stationary initial player line, not three minutes of constant firing. Paths reused 7,300 cached cell plans including repeated retries. Further study should isolate persistent choke points and recovery loops. The earlier 60-second run was already at 461 shots. Repeated selection of one roster member improved from 4.88 ms to 0.08 ms for 50 selections in the 300-actor scenario. These timings measure script dispatch, excluding display and player input latency.

No private assets were copied or altered. No new reference scan, second computer, Blender conversion, graphics quality downgrade or cloud runtime was used.

## Correctness and strategic continuity

Both local foundation runs passed all 19 test suites, including the new scaling suite. The latter covers indexed targets, a moved target, cover invalidation, leadership succession, alternating movement, immediate orders, immutable cached routes, long routes, claim expiry, bridge collision indexing, clearance after overlapping obstacle removal and bounded tracers. Existing combat, transport, production, economic, geographic and engagement tests were retained. A synthetic slow baseline check verified that the performance runner throws on a major relative regression.

| Two concurrent fields | Detailed | Portable |
| --- | ---: | ---: |
| 20 focus changes, ms total | 1.745 | 1.630 |
| Static memory delta, MiB | 325.1 | 15.0 |
| Field callback time over 90 paced background frames, ms combined | 66.69 | 53.38 |
| Live save, ms | 14.15 | 13.67 |
| Reconstruction, ms | 168.47 | 154.34 |
| Settlement, ms | 0.77 | 0.89 |

These headless costs exclude GPU rendering. About 1.48 seconds advanced on each field. Save/load assertions include reload progress, decision timing, occupied structures, independent settlements, withdrawal, support waves and strategic inventory. This validates state continuity, not bit-exact replay. No separate abstract combat engine or new authority was introduced. The main background limitation is retained scene and physics memory.

## Final repeat and limits

The adjacent phase_2k.csv records the complete graphical matrix, including CPU time, process memory, worst frame, per-system script counters and simulation progress. The final one-minute comparison after the bridge safety pass measured 38.48 FPS, 25.99 ms mean, 31.54 ms p95 and 45.93 ms maximum. The mean interval fell 75.9% from the original, with 60.07 simulated seconds, 461 shots and 28 losses after one reinforcement. Field script time fell from 45.51 s to 17.52 s. The final 120-frame paused view averaged 16.75 ms after the active sample. This separate diagnostic retains rendering and animation but stops simulation. It suggests both the visual workload and physics still matter. It is not a GPU-only measurement.

The 150 mixed and vehicle-heavy runs reached 70.11 and 65.37 FPS. The 71-building run reached 140.40 FPS with one scripted destruction and navigation update. At 500 actors a 15-second diagnostic averaged 23.02 FPS, p95 52.30 ms, while advancing 15.13 simulated seconds. This short stress case does not establish sustained 500-actor playability. Keep the normal 320 limit. The next priorities are congestion recovery, per-frame draw cost and hidden world memory. No claims about 1,000 actors or other hardware.
