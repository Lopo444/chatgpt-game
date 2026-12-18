# Phase 6D.1 field verification

Tested locally on DESKTOP-5K1EKT2 with the RTX 3070, driver 616.56, Godot 4.4.1 stable 49a5bc7b6 and OpenGL Compatibility. Development started at `2cf24a7` on `feature/combat-phase6d`.

## Play a campaign battle

1. Select an infantryman outdoors and press **V**. The same soldier enters first person with a captured cursor. Move the mouse to look, hold **RMB** to aim, fire with **LMB**, reload or cancel with **R**, and cycle the selector with **M**. Semi and burst require fresh presses. Hold for automatic fire.
2. Use **WASD** for movement. **Shift** with forward movement uses full pace while standing, able, off aim and clear of firing or reload. **Ctrl** toggles crouch and **Z** toggles prone. **K** keeps the existing follow command.
3. The **1–9** strip reads the selected kit. The current rifleman has **1** rifle, **2** pistol and **3** dressing when supplied. Select the dressing and click to stabilize the most urgent accessible bleeding friendly within 5 m, including yourself. Empty slots have no action. A burst or reload locks switching. Observation optics belong to issued weapons. No standalone grenade or binocular inventory currently exists.
4. **V** returns to RTS. **Esc** pauses and releases the cursor, and resumes on a second press. Focus loss clears held controls. Death, incapacitation and leaving the field release possession. **V** on armor starts chase view. Use the mouse, center reticle and LMB. The tank keeps **I** crew view and its existing crew, hatch, reverse and repair controls.
5. In RTS, **T** selects a squad and **F6** cycles Direct, Assist and Autonomous. The right panel describes the lead selection's task, movement or replan, objective or grid and friendly intelligence within 90 m. A report can be stale or approximate. No unseen enemy location is supplied. On the minimap the tinted bands show potential deployment regions.

## Campaign and validation

Fresh sites use **2,000 × 2,000 m**. Blue deploys at +Z and red at −Z, 24–250 m from their respective edges. Placement checks open reachable cells, slope, water, obstacles, trunks and spacing. Minimum gaps are 4 m foot, 16 m armor and 8 m mixed. Campaign support tries friendly lanes and rejects enemies within 90 m. A blocked wave waits for a valid placement. Active battles and previously damaged sites without a preset retain their original small geometry.

The sector harness uses balanced synthetic campaign rosters on seed 442217. Each count passed pairwise spacing, placement, empty opening contact lists and friendly reinforcement entry. Six actors per run traversed real routes to three objective areas with stationary allies still present. Three squad members finished within 20 m of the middle soldier. The other movers were a tank, a reinforcing infantryman and a reinforcing tank. A forced stuck timer exercised replanning. The longest run took 320 simulated seconds. These checks isolate locomotion from fire and autonomous retasking. They do not require an entire army to reach a single point.

JSON round trips restored all three rosters, active paths, a partial AI batch, ammunition, a crater and fog state. Real campaign tests covered saving after possession and losses, simultaneous fields, wave queues, physical retreat, settlement and returning to a damaged site. A synthetic legacy save with the new preset and route-slice fields removed restored the 140 m layout, actor position and crater. The optional two-hour hold-fire scenario also passed. Test fixtures now allow sector travel time and position a medic within treatment range.

## Opening maneuver performance

Detailed graphics, 1920 × 1080, VSync disabled, one 12-second run per size after warm-up. Minimum FPS is the reciprocal of the slowest rendered frame. Static memory is Godot's end-of-run allocation counter. It excludes driver and full process memory. Navigation time covers AI route requests and reservations, excluding generation. These are opening maneuvers before close combat.

| Actors | Closest enemy | Avg FPS | Min FPS | p95 frame | Worst frame | Static MiB | AI requests | Total route time |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 72 | 1,638 m | 463.1 | 81.9 | 5.08 ms | 12.22 ms | 219.7 | 138 | 72.08 ms |
| 150 | 1,662 m | 245.4 | 47.1 | 9.77 ms | 21.25 ms | 234.2 | 282 | 150.45 ms |
| 300 | 1,590 m | 72.9 | 25.0 | 22.09 ms | 39.92 ms | 264.4 | 568 | 286.86 ms |

Busy sectors distribute each of four AI cohorts over five batches while retaining the two-second decision rotation. A separate before-and-after check at 1936 × 1089 reduced the 300-actor peak from 98.55 to 39.92 ms, with average FPS changing from 75.0 to 72.9. Some stutter remains. Different seeds, cameras, heavy combat and background campaigns can change the result.

## Reproduce

From the repository root with `$g` pointing to the local Godot console executable, run the following in PowerShell. For the fallback pass set both environment values to `'1'`. Keep local captures under the ignored reports directory.

```powershell
$env:FIELD_PORTABLE = '0'
$env:FIELD_SIMPLE_VIEW = '0'
pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GamePath "$PWD" -GodotPath $g
& $g --path . --windowed --resolution 1920x1080 --disable-vsync --script res://tests/direct_control_test.gd
& $g --headless --path . --script res://tests/operations_endurance.gd
foreach ($n in 72,150,300) {
    & $g --headless --fixed-fps 60 --path . --script res://tests/sector_benchmark.gd -- $n
    & $g --headless --path . --script res://tests/sector_benchmark.gd -- $n --restore
    & $g --path . --windowed --resolution 1920x1080 --disable-vsync --script res://tests/sector_benchmark.gd -- $n
}
```

The control test injects Godot input events and window focus signals, checks actual graphical mouse modes and saves `tools/reports/control61_*.png`. The deployment photos use a stopped observer camera for each side. The normal campaign captures retain fog. The fallback weapon geometry is intentionally simple. The motion regression now checks for a visible fallback weapon when the private animation rig is unavailable.

Synchronize the gameplay branch explicitly before moving machines. Install private assets separately. See the [Phase 6E handoff](phase6e_handoff.md).
