# Phase 6C | Infantry combat and field presentation

18 December 2026 · RTX 4070 workstation · Godot 4.4.1 stable · feature/asset-phase6

Verified a clean checkout at 63c5cccad4869619109f4199865317ecffda2297 before implementation. Work stayed on the second PC. No push or remote asset transfer. The local review folder is C:\workspace\FieldDelivery6C.

## Play

Start the existing tactical scene. In the standalone game, select an infantryman and press Space to run. Press V for direct control and I for the first-person camera. Drag the right mouse button to look. Hold Shift to aim. Press M in either command view to change the selected infantry weapon's mode. Press LMB once for semi or a burst. Hold it for automatic fire. Release and press again for another burst. R reloads or cancels, Y changes weapon, C changes stance and V returns to RTS. The existing carrier use of M remains available. Select an issued observer for the optic and suppressed presentation.

To launch locally from the project root in PowerShell, choose one command. The project's Compatibility default stays intact.

```powershell
$Godot = 'C:\Godot\Godot_v4.4.1-stable_win64_console.exe'
& $Godot --path . res://scenes/tactical/rts_demo.tscn
& $Godot --path . --rendering-method forward_plus --rendering-driver vulkan res://scenes/tactical/rts_demo.tscn
```

## What changed

- The close rifle replaces the plain silhouette with separate receivers, handguard, rails, barrel, stock, controls, magazine, sights and optional accessories. The pistol has a separate barrel opening, slide, hammer, slide catch, sights, trigger and magazine group. Blender evaluates the local source meshes and a gloved idle pose. Runtime materials use anisotropic color, normal and packed material maps at up to 2048 pixels. The arm and hand finish was corrected after inspecting the initial overexposed renders.
- Line and observer assemblies share the carbine receiver and inventory identity. The observer adds the optic, laser, alternate muzzle, finish and a quieter firing layer. Its existing gameplay modifiers remain in the package. The close third-person assembly uses the same geometry within 6 m, drops it beyond 9 m or when inactive, and retains the Phase 4 animated base model. Distant troops use the earlier sockets and reduced animation sampling. The portable profile needs no high-resolution pack.
- The infantry loadout owns selector memory per firearm, recoil recovery, remaining burst and AI volley state. The unit owns cooldown and the existing single shot and damage path. The rifle supports safe, semi, three-shot burst and auto. The pistol supports safe and semi. The default is semi. Manual intervals are 200, 89 and 105 ms respectively for the rifle and 220 ms for the pistol, quantized by simulation ticks. The AI retains deliberate pauses between shots or volleys. An invalid press during recovery cannot queue a delayed semi or burst. Changing the camera preserves a burst in progress. Leaving possession clears live input. Once back in RTS an AI shot requires an eligible target and stance.
- The existing 20 + 80 rifle and 8 + 16 pistol issue stays intact. Reload completion transfers rounds once. Cancellation moves no ammunition. A loaded legacy kit without the optional fire record starts in semi. Invalid selectors or impossible burst counts fail validation. Camera offsets, physical input and effects are transient. Shots at units retain the existing hit roll and accounting. Free aim uses a finite ray with stance-dependent eye height. A blocked or out-of-range screen candidate no longer swallows a trigger press.
- Recoil responds to weapon, stance, movement and aiming. One valid shot supplies the trigger motion, camera and weapon lift, ejection port, flash, smoke, spatial blast and tracer. The pistol cycles and holds its slide back when empty. The rifle source has an integrated upper receiver and no detached bolt or charging handle. It has trigger motion, ejection, magazine travel and recoil, with no independent bolt or handle animation. The 24 Phase 4 clips remain in place. The close rig uses the animation mixer, a constrained support arm, pitch and recoil offsets, and smoothed stride speed. The reload phase follows the existing timer in both views.
- A tracer can carry a delayed contact without rendering a visible streak. The optional shooter reference in show_tracer supplies the live muzzle and ejection transforms. The existing shell path remains separate. Soil, pavement, concrete, metal, armor, wood and vegetation use different response combinations. The generated scenes use forest clusters and buildings. Wood and generic metal were also exercised as tagged test surfaces. Ground marks and temporary wall marks use small textured quads. Moving armor receives sparks and smoke. Building contact uses the generated collision box when available. The tactical cover radius and damage decision stay unchanged.
- Presentation has a 96-piece pool, 96 tracer slots, a single transient near light and up to 14 spatial voices per field. The close pass uses gravity-driven brass, a shaped flash and localized light. Distant effects shed detail. Original synthesized gun, action, reload, casing and impact sounds have distance falloff, pitch variation, a quieter suppressed layer and a different seated tail. No suitable local recorded firing set was identified. This is a synthetic mix with simple reflections. The clip gain was raised 15 dB for review, with a measured encoded peak of −6.5 dB. The game gain stays unchanged.

## Rendering choices

ACES exposure, sky reflections, cooler ambient light, warm sun, adjusted haze and revised shadow bias improve material separation. The 175 m directional shadow budget and the foliage proxy policy remain in place. Compatibility uses two blended cascades. Forward+ uses four, near-weighted distribution, 2× MSAA on an otherwise unmultisampled viewport and short-range SSAO for contact. The Vulkan route was rendered on this GPU. These are quality options, with no project-wide renderer migration.

The direct sun and sky work over generated terrain without baking or rebuilding local GI volumes. SDFGI, VoxelGI, local probes, SSIL, SSR and volumetric fog were considered but left off. Their cost, scene coverage or screen-edge artifacts would need a dedicated study in mobile cameras and large streaming fields. The near light is bounded, so clustered lighting is available without a large light population. MSAA avoids temporal history on recoiling sights. Existing shadow filtering and alpha-tested foliage remain. Cross-renderer pooled meshes and soft marks cover short effects without requiring Forward+ decals or GPU particles. These choices were evaluated by design. Only the selected renderer configurations and the extra Compatibility shadow trial were benchmarked.

## Measurements

Local graphical runs used the existing combat benchmark with VSync disabled, 88 buildings and a fixed 15-second sampling window after camera setup. The 72-actor case is standard, 150 is mixed at 1440p and 300 is the infantry-heavy legacy layout matching the earlier scale test. All six runs advanced combat and dispatch. Each started with the labeled population and dispatched one additional unit. The measured window is the overview battle, not sustained first-person play.

| Renderer | Actors | Pixels | Avg FPS | Min FPS | Mean ms | p95 ms | Max ms | CPU cores | GPU % | RAM MiB |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Compatibility | 72 | 1920×1080 | 431.61 | 22.65 | 2.317 | 4.458 | 44.144 | 0.95 | 97.3 | 625.0 |
| Compatibility | 150 | 2560×1440 | 185.57 | 20.43 | 5.389 | 9.994 | 48.943 | 0.98 | 99.7 | 660.3 |
| Compatibility | 300 | 1920×1080 | 103.82 | 17.10 | 9.632 | 17.232 | 58.487 | 1.05 | 52.2 | 642.4 |
| Forward+ | 72 | 1920×1080 | 287.77 | 24.34 | 3.475 | 4.377 | 41.079 | 0.99 | 97.4 | 669.3 |
| Forward+ | 150 | 2560×1440 | 126.26 | 22.19 | 7.920 | 9.224 | 45.057 | 1.09 | 97.5 | 655.4 |
| Forward+ | 300 | 1920×1080 | 120.40 | 19.24 | 8.306 | 13.889 | 51.977 | 1.01 | 65.4 | 668.7 |

Minimum is 1,000 divided by the single longest frame in ms. Short spikes went below 24 FPS. CPU is sampled process CPU seconds per wall second across launch and simulation. RAM is peak sampled working set. GPU is device-wide utilization from roughly one sample per second in the final 14 seconds, including any other desktop activity. The CSV includes device memory and static memory deltas. Single runs cannot establish long-session memory stability.

The original 300-actor report was 127.5 FPS, with 14.868 ms p95 and a 92.948 ms maximum in its log. The new default averages 18.6% lower and Forward+ averages 5.6% lower. Both had shorter worst frames in these samples. Four cascades in the initial Compatibility trial cost about 4,731 draws per frame at 300 actors and yielded 92.69 FPS. Returning that renderer to two cascades reduced this to 3,533 draws and raised average FPS to 103.82. The exploratory 72-actor trial had a 360 ms outlier that did not recur in the final run. No definite cause was established. The raw trial and the final default are both retained under performance. The next performance investigation should isolate render submission, animation time and cold shader costs at 300 actors.

## Validation and limitations

Both full foundation runs passed. Each includes two startup checks and 27 test scripts, including the new fire_control_test. The 58 passes cover the existing detailed and portable paths. No existing assertions were relaxed. The new test exercises trigger edges, cooldown, burst release, automatic stopping, safety, empty and reloaded pools, cancellation, switching, malformed save data, legacy data, recoil, animation, AI, independent kits, visible contact timing and duplicate-damage prevention. The existing concurrent test covers multiple live fields. Deployment spacing, persistent bodies, mobile vehicles, supply settlement and shell impact checks remain in the suite. The original private asset manifests matched 464 base files, two geography additions and two project dependencies. The mechanics resource hashes also matched.

The gallery provides 46 unedited 1080p frames. The earlier view captures were taken before lighting changes with the original view selected at the same camera position. Each renderer supplies 22 new frames. In the still sequence soldier #1 moves from 20 to 19 to 16 to 12 rounds, holds at 12 on safe and retains 12 + 80 with 1.7167 seconds remaining across RTS and reentry. The exchange finishes at 20 + 72. The observer fires in both views. An armor target remained at 249.433962 HP after the visual contact. Capture scripts deliberately set up the camera, select a package, advance time and force a high-probability armor hit for inspection. The separate 17-second 720p, 30 FPS movie uses a longer automatic burst and real engine audio. It is a controlled demonstration, not a benchmark.

This is a development pass. Close inspection can still reveal finger contact errors, generic hand motion on reload, or near-wall clipping. The optic uses camera zoom and a transparent lens. The terrain-clipping limitation predates this change. Cover shapes and flat marks approximate some irregular surfaces. No full dual-render optic, real recording library, independent rifle bolt, per-finger retargeting, or endurance certification is claimed.

## Reproduce and synchronize

Use the [asset guide](phase6c_assets.md) for attribution, calibration and rebuild details. The private delta is local only. Apply the code commits to an authorized checkout with the earlier private packs already installed. The local private-arms.zip contains only assets/local_detail/arms and its credits and import settings. Check arms-manifest.csv, preserve existing local edits and run the editor import before playing. Do not add the pack, source scenes or generated frames to Git. The original machine was untouched. The older view can be selected with FIELD_SIMPLE_VIEW=1. FIELD_PORTABLE=1 exercises the reduced profile.

```powershell
& $Godot --headless --editor --import
$env:FIELD_PORTABLE = '0'
pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath $Godot
$env:FIELD_PORTABLE = '1'
pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath $Godot
$env:FIELD_PORTABLE = '0'
& $Godot --windowed --resolution 1920x1080 --disable-vsync --script res://tools/arms_capture.gd
& $Godot --windowed --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --disable-vsync --script res://tools/arms_capture.gd
& $Godot --windowed --resolution 1280x720 --rendering-method forward_plus --rendering-driver vulkan --fixed-fps 30 --write-movie ../inspection.avi --script res://tools/arms_movie.gd
pwsh -NoProfile -File tools/measure_field_arms.ps1 -GodotPath $Godot -Renderer Both
```

Code history starts with 278dce7 for assets and lighting, b02d29c for shared combat and presentation, c0f1f5b for validation and profiling, and 24997ad for the movie harness. See commits.txt, changed-files.txt and git-status.txt in the local delivery for the complete final revision, paths and workspace status.
