# Phase 6A • military equipment in the tactical scene

**Local milestone on feature/asset-phase6.** The project now assigns equipment packages to existing tactical counters, shows those changes on detailed models and keeps component failures and weapon state in the existing loadout snapshot. The equipment is generated from code and previously installed private assets. No new model pack is required.

## Try the changes

Launch `res://scenes/tactical/rts_demo.tscn` in Godot 4.4.1. Select an Abrams and compare the Line and Guard labels. The opposing family uses the Leopard scene. Guard has darker olive panels with fasteners below the turret. A disabled part appears in the selected unit's condition text. Stop and let stress fall before pressing **P** to spend an available repair spare.

Select an Observer, press **V** for direct control and **I** for first person. **Y** cycles the rifle and pistol when not reloading. **R** reloads the active magazine and **C** changes posture. Returning to the tactical camera preserves ammunition. Observe the optic, sidearm sights and weapon-specific kick. The optic is a visual attachment with a steady-fire modifier. It does not implement a magnified sight picture.

## Vehicles and simulation

The existing asset registry resolves the team model. The new field_packages.json defines shared tank equipment and two soldier packages. Deterministic assignment uses tactical IDs in pairs, alternating Line and Guard and choosing one observer pair in four infantry pairs. Spawn order can affect the mix. No extra item is withdrawn from campaign stock, and no new procurement category or manual loadout picker was added.

| Package | Change from existing issue |
|---|---|
| Line | Standard armor, pace and ammunition, light finish adjustment |
| Guard | Armor factor 1.12 rounded to an integer, pace factor 0.88, olive paint and segmented skirts |
| Rifleman | Standard service rifle, pistol and original ammunition pools |
| Observer | Mounted optic, stationary rifle accuracy factor 1.08 before hit cap, rifle cooldown factor 1.12. Sidearm unchanged. |

These are fictional gameplay packages with tuning values. They do not represent measured specifications of real military variants.

- The tank controller uses the original gun and turret pivots. Tracking slews while a target is known. At firing time the existing shot function resolves exact alignment, so sudden target changes can still snap. Barrel recoil follows the elevated axis. The common chassis pitches under speed changes and keeps the gun and turret attached. Treads retain their original UV motion.
- Color modulation and roughness adjustment preserve the original material maps. Finish resources and generated skirt meshes are shared. Belt offsets remain per vehicle. Disabled systems darken the affected assembly. This is coarse damage feedback without localized holes, dynamic mud or a layered wear simulation.
- The first qualifying hit keeps the existing degraded sight or drive state. Subsequent frontal hits can disable traverse then the gun. Repeated side or rear hits can disable a track or engine. This is an aspect-based game abstraction. Both mobility failures stop movement. Either firing assembly failure locks tank fire before ammunition debit. One spare clears one critical fault first, leaving underlying degradation. Health, ammunition, cargo, passenger accounting and settlement stay with their original owners.
- Existing saves without the new fields default to Line and no critical failures. The original drive and sight flags are preserved. New snapshots reject foreign packages and invalid failure masks. Crew labels are metadata. Individual crew injury, seat transforms, playable interiors, rotating road wheels, opening hatches and independent wheel suspension remain future work.

## Infantry and weapons

The original Phase 4 clips still drive locomotion, stances, firing and reload timing. Close aim poses receive extra elbow clearance. The sidearm uses a two-bone support-arm adjustment. The reload grip blends toward a lowered axis while the existing reload clock controls completion. Observation of the carbine's geometry led to an updated muzzle and optic location. The active slot drives shared third-person and camera geometry. The service rifle and sidearm each define a family, mode metadata, response, attachment points and action name. Their original magazine and reserve data remain in loadouts.json. Existing trigger, accuracy, damage and ammunition logic remains authoritative for AI and player control.

The new pistol, optic and first-person sleeve are generated geometry. The first-person finger and cuff shapes remain simple. A low reload can still bring the hands close to the vest, prone elbows may touch uneven ground, and the support hand can drift during pose changes. A physical magazine swap, ejected cases, selectable fire modes, new projectile physics and penetration simulation are outside this pass. The ejection marker is a socket only.

## Evidence

The local review folder C:\workspace\FieldDelivery6A includes 23 Godot screenshots, raw measurements, test logs and inventory.csv. The asset review is in phase6a_assets.md. The captures use the real tactical deployment with updates paused, HUD hidden and scripted poses, aim, shots and damage. They are inspection views, not recordings of a live battle. The fallback keeps the original public models and skips the private cosmetic layers.

Reproduce with the Godot 4.4.1 console executable from the project root. Substitute its full path for godot if needed.

```powershell
godot --headless --editor --import
godot --headless --script res://tests/equipment_test.gd
godot --windowed --resolution 1920x1080 --disable-vsync --script res://tools/equipment_capture.gd
foreach ($mode in 0,1) {
    $env:FIELD_PORTABLE = "$mode"
    pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath (Get-Command godot).Source
}
Remove-Item Env:FIELD_PORTABLE
foreach ($case in 'standard','mixed','large') {
    pwsh -NoProfile -File tools/run_scale_checks.ps1 -GodotPath (Get-Command godot).Source -Scenario $case
}
```

## Validation and performance

Both detailed and FIELD_PORTABLE=1 runs passed two startup checks and 24 regression scripts on the RTX 4070. Tests covered command, geography, concurrent battles, campaign, economy, inventory, motion, damage, movement, transport and save restoration. The additional equipment test checked both families, tradeoffs, repeated hits, movement lock, ammunition conservation, repair costs, old saves, invalid masks, slot changes and restored field state. The first path audit identified a screenshot prefix that looked like a missing resource. Changing it to path_join fixed the issue. Initial headless import logged ten null texture messages from the dummy renderer. Subsequent editor initialization was clean.

The final distance optimization was checked with a separate detailed run using isolated user data. Five scripts intentionally log invalid input errors. The diagnostic lists matched the fallback run and all five reported success. No existing assertions changed. The graphical pass exercised the committed gameplay logic. The capture script uses a borderless 1920 × 1080 viewport to avoid a Windows sizing reduction.

The project's scale harness ran one uncapped sample per case per revision with the existing huge fixture. Standard and large use 1080p, mixed uses 1440p. The first two last 15 seconds and the last runs for 60 seconds. CSV stages base, final and tuned identify the pre-edit, first implementation and optimized runs respectively.

| Actors | Baseline FPS | First pass FPS | Tuned FPS | Baseline / tuned p95 ms | Baseline / tuned peak working set MiB |
|---|---:|---:|---:|---:|---:|
| 72 standard | 418.47 | 418.55 | 427.50 | 3.75 / 3.76 | 487 / 494 |
| 150 mixed | 187.40 | 186.64 | 193.16 | 8.99 / 8.07 | 477 / 508 |
| 300 large | 139.01 | 128.47 | 150.11 | 16.07 / 12.64 | 554 / 562 |

At 300 actors, cumulative profiled visual update time fell from 5.38 seconds on the first implementation to 4.32 seconds after tuning. The extra arm correction now runs within 40 m. The previous critical elbow fixes remain at all ranges. Pose sampling drops to a 75 ms interval beyond 75 m, then 125 ms beyond 120 m. Finish updates compare package and damage state before touching materials. The main costs still include high-detail models, collision and many draw calls. There is no new tank mesh LOD chain. Peak memory increased in all three comparisons. Combat outcomes also differ from the original branch, including 1,052 versus 1,100 shots at 300 actors. These runs show practical performance on this PC, not guaranteed gains or measurements on the main PC.

## Local handoff

The clean starting revision was 996a71a on feature/asset-phase6. Local checkpoints include 9f4b774 for packages and component damage, 765256d for presentation, cdac552 for tests and capture tools, and b5f9386 for distance and cache tuning. The final documentation and capture checkpoint appears in commits.txt. See changed-files.txt for the complete path list and git-status.txt for the final branch and worktree.

The owner controls synchronization. No push, merge, upstream change or primary-PC operation was performed. Transfer only the reviewed branch through the normal Git workflow. Retain the existing private packs on the receiving machine. Use the matched original Phase 5 source revision for its historical installer if setting up a fresh private tree, then update the code while preserving that tree. Its old code-checksum test is not a Phase 6A compatibility check. Reimport and run the checks above after synchronization. No public redistribution of private assets is implied.
