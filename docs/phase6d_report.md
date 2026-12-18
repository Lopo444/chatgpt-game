# Phase 6D combat and operational intelligence

Local verification on 18 December 2026 used Godot 4.4.1 stable (49a5bc7b6) on the primary Windows machine, RTX 3070, NVIDIA 616.56. The canonical checkout is `D:\workspace\chatgpt-game` on `feature/combat-phase6d`. Work began at `ac98c93`. The project default remains Compatibility.

## Playing a campaign battle

- Select troops and use **F6** to cycle Direct, Assist and Autonomous. Stop clears intent. Right-click sets a destination. **T** selects the squad. The dashed route belongs to the lead selection. **V** takes or releases direct control and **I** changes the view. The same counter keeps its kit, wounds and ammunition.
- Check the minimap for sensor range and contact reports. Sound gives an approximate position. A lost sighting fades in place. The map circles show nominal range. Sight tests also account for terrain, smoke and obstacles.
- **F9** near a casualty prioritizes treatment. Nearby soldiers use finite dressings. A transport with a free seat can evacuate a stabilized casualty. **M** on a supply carrier transfers ammunition. Infantry retain their existing fire-mode control.
- Deploy an actual mechanized wave and select a Dragoon. **Ctrl + right-click** orders a blast and **Ctrl + Shift + right-click** orders smoke. The target must be near a current sighting and within the support gun's indirect range. Each mission spends a shell from the issued pool. Observing impacts improves the next nearby correction.
- Use **Withdraw** in the battle list to start a physical exit. **F7** enables or disables automatic player withdrawal and cancels an active exit. Manual approval is the default. Troops already clear of the field stay out.

## How the simulation works

| Area | Authority and limits |
| --- | --- |
| Direct fire | FPS and RTS feed the same tactical unit and loadout. The simulation spends a round, applies seeded dispersion, drag, drop and distance-based terrain sampling, and checks the nearest contact and intervening materials. Very short flights resolve in the launch tick. Longer flights recheck the victim at impact. Up to 512 flights can be pending. A grazing impact can produce one reduced-energy reflection. Visual effects never apply damage. |
| Protection | Game-defined front, flank and rear armor, obliquity and a consumable Guard layer gate penetration. The existing crew, drive, sight, turret, breech and repair systems handle component consequences. The hull and infantry hit volumes and injury-zone distribution are approximations. Round data use game values. |
| Intelligence and plans | Both teams maintain confidence, source, observation time, kind and last reported position. Unknown contacts are absent. Visual, observer, vehicle and noise reports feed target selection, planning and the HUD. Four planning cohorts share squad tasks. Units screen, flank, seek cover, alternate support and movement, or move for aid and supplies. AStar applies temporary faction-specific threat costs and restores base terrain weights. Plans rebuild from saved intent, task, path, squad and observation state. |
| Operational decisions | Campaign ownership and capture progress continue without ticket victory, morale checks or time limits. Standalone skirmishes retain their own tickets. Command weighs ammunition, crew, losses, pressure from contacts, defensive positions, medical capacity and incoming support over repeated reviews. Withdrawing units leave buildings, route to their own edge and retain defensive fire. An immobile vehicle can use a spare or leave an inert hull. Campaign settlement waits for physical exit or loss of combat effectiveness and pending rounds. |
| Casualties and logistics | Bleeding, functional impairment, incapacitation, stabilization, evacuation and recovery affect the original roster member. Dressings and caliber-priced carrier cargo are finite. Surviving cohorts retain IDs, HP, wounds, crew losses, kit, remaining rounds, cargo and equipment under the original formation. Splits keep issued cohorts intact. Unused reinforcement waves are recalled. |
| Persistence | Combat snapshot version 1 extends the existing campaign format. Older snapshots use defaults for absent fields. Unknown combat versions and conflicting identities are rejected. Flights, smoke, contacts, orders, exit flags and injury timers round-trip. A seeded record preserves damaged buildings, cleared cover, crater cells and abandoned hulls. Craters slow traffic and increase path cost. Hulls block navigation and provide cover. The latest matching site can be reused while present in the 40-entry history. Effects and individual debris particles are transient. |

## Validation

The initial Phase 6C baseline passed 29 checks per profile. The final foundation runs each passed the main scene, the tactical scene and all 28 test scripts. That gives **30/30 detailed and 30/30 fallback**. Editor initialization, project and asset validation, resource paths and Git whitespace checks passed. The fallback run set both FIELD_PORTABLE and FIELD_SIMPLE_VIEW to 1. The command hierarchy test caught an empty veteran field after splitting and merging fresh formations. The implementation was corrected and the original equality assertion passed.

The optional endurance and return-to-site tests passed in both profiles. With enemy ammunition exhausted, the AI ordered withdrawal. Mobile survivors crossed the exit band. A disabled vehicle left one hull and the enemy tank inventory fell from eight to six. After saving, loading, advancing the campaign by an hour and re-engaging at the same site, the crater, ruin, hull, wounded counter identity, four loaded rounds and used dressing persisted.

The resource scanner reported optional generator overrides for road albedo, trees, buildings and rocks. The complexity script reported an obsolete PowerShell parameter. Negative tests deliberately log rejected speeds, malformed saves, construction requests, locations and IDs. The final campaign, first-person, texture and benchmark logs contained no errors or warnings.

The two-hour hold-fire scenario used two campaign counters and 432,000 fixed steps, reloading after one hour. Red controlled Bravo while both ticket values were zero. Both sides remained in play. This tests duration and persistence under low activity. It does not establish hours of sustained large-scale combat.

The private package contained 3 GLBs, 37 textures, 40 import sidecars and one Markdown file. GPU readback covered all 37 textures. The rifle, pistol and hands had 17, 16 and 4 surfaces respectively. Both backends displayed the gloved grip, iron sights, pistol and optic. The isolated headless import reproduced three dummy texture errors. A separate editor import also logged a render-thread finalization error and a shutdown leak warning. These did not recur during gameplay capture. No private asset was edited.

### Rendered evidence

The local capture driver stages positions, one injury, structural collapse and an ammunition shortage on a real campaign field. It uses the game's existing commands, movement, damage, intelligence and campaign save/load paths. These are controlled demonstrations. The following 1920×1080 frames are in the ignored `tools/reports` directory on the primary PC. Forward+ campaign files add `vk_` after `phase6d_`.

| Local PNGs | Observed result |
| --- | --- |
| `phase6d_squad.png` | Selected squad moving with a projected path and autonomous screening task |
| `phase6d_observed.png`, `phase6d_screened.png` | Same viewpoint before and after smoke obscured the enemy |
| `phase6d_impact.png` | A penetrating hit reduced the tank from 250 to 216 HP and damaged its sight |
| `phase6d_cover.png`, `phase6d_reloaded.png` | Concrete stopped the rifle shot. A subsequent collapse left rubble after save/load |
| `phase6d_treatment.png` | Stabilized prone casualty beside the soldier who used a dressing |
| `phase6d_artillery.png` | Dragoon magazine dropped from 12 to 11, with smoke and a new crater |
| `phase6d_withdraw_start.png`, `phase6d_withdraw.png` | After the AI chose withdrawal, the observed tank moved from z −36.0 to −42.6 in 1.92 simulated seconds |
| `arms_after_rifle.png`, `arms_after_pistol.png`, `arms_after_ads.png`, `arms_after_scope.png` | Compatibility first-person views. The Forward+ set uses `arms_quality_` |

## Performance

Godot 4.4.1 stable console build, OpenGL Compatibility, detailed assets, 1920×1080 window, VSync off. Sequential 15-second samples in the existing huge-map benchmark with 88 buildings. The starting counts include the original mixed roster. The 150 case adds mixed vehicles and infantry and the 300 case adds infantry. The harness buys one Dragoon during each sample. No other test suite ran during this pass.

| Start | Average FPS | Minimum FPS | P95 ms | Worst ms | Worst at s | Frames over 41.67 ms | Peak static MiB |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 72 | 320.3 | 24.3 | 6.16 | 41.08 | 1.31 | 0 / 4805 | 75.3 |
| 150 | 150.5 | 34.7 | 12.94 | 28.85 | 0.03 | 0 / 2259 | 90.0 |
| 300 | 65.4 | 18.3 | 24.09 | 54.51 | 0.05 | 1 / 982 | 125.7 |

Mean instrumented microseconds per physics step follow. Orders include navigation. Scans and detection include line-of-sight work. The projectile counter includes launch presentation dispatch and pending impact processing. These timers may overlap.

| Start | Orders | AI navigation | Target scans | Intelligence | Projectile | Launches | Texture MiB |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 72 | 17.2 | 3.5 | 259.9 | 208.9 | 80.5 | 351 | 253.7 |
| 150 | 32.7 | 9.2 | 420.6 | 624.4 | 104.4 | 429 | 253.9 |
| 300 | 74.8 | 31.2 | 728.0 | 1233.3 | 127.7 | 467 | 257.3 |

Average FPS uses the entire sampled frame interval. Minimum FPS is the reciprocal of the single slowest frame. Peak static memory samples Godot allocations and excludes full process and driver overhead. Texture memory is the renderer's end-of-run count. This is a short local profile. Frame spikes varied across runs. The initial pass recorded a 153.8 ms frame at 72 units and an 84.2 ms frame at 300. The data do not isolate a single cause or establish a guaranteed 24 FPS floor.

## Remaining limitations

- Infantry and vehicles still represent grouped campaign equipment. The campaign allocates personnel proportionally to equipment losses and separately records organic crew deaths. The simulation does not track every strategic person as an individual. A stranded casualty is carried into settlement as wounded. There is no prisoner or field-hospital system.
- Local planners use heuristics. A request for support communicates need and depends on existing dispatch controls. Reserve assignment, coordinated retreats and recovery of disabled vehicles remain limited. If no route is open, a unit retries. It cannot skip directly to safety. Completed withdrawal uses the existing campaign reserve destination.
- Direct fire uses approximate shapes and a predicted path. Moving units can evade delayed shots. Material layers are evaluated at launch. Artillery uses a sampled arc with a radial effect and shared shell inventory. Destruction uses the existing building damage stages and bounded terrain records. There is no per-wall fracture solver, supply-cache network or counterbattery system.
- The 5–15 km battlefield remains a scale goal. These benchmarks use the existing huge skirmish map. Campaign sectors keep their current dimensions. A useful next test is a long, dense urban battle with simultaneous withdrawals, obstructed exits and repeated reinforcement waves.

## Reproduction and Git

Run in PowerShell from the canonical checkout. The two profiles use separate runtime settings and the local console executable. Use a disposable user-data directory for test saves.

```powershell
$Godot = (Resolve-Path .godot/runtime/*console.exe).Path
$env:APPDATA = "$PWD/.godot/verification6d"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
foreach ($mode in '0','1') {
    $env:FIELD_PORTABLE = $mode
    $env:FIELD_SIMPLE_VIEW = $mode
    pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath $Godot
    & $Godot --headless --path . --script res://tests/operations_endurance.gd
}
$env:FIELD_PORTABLE = '0'
$env:FIELD_SIMPLE_VIEW = '0'
& $Godot --path . --rendering-method gl_compatibility --script res://tools/phase6d_capture.gd
& $Godot --path . --rendering-method forward_plus --rendering-driver vulkan --script res://tools/phase6d_capture.gd -- vulkan
foreach ($case in 'normal','mixed','infantry') {
    & $Godot --path . --windowed --resolution 1920x1080 --rendering-method gl_compatibility --disable-vsync --script res://tests/combat_benchmark.gd -- fast $case
}
git diff --name-status ac98c93..HEAD
git log --oneline ac98c93..HEAD
```

| Checkpoint | Main changes |
| --- | --- |
| `5fb77c9` | Shared direct fire and ammunition definitions |
| `0c7ce1a` | Detection, memory and fog of war |
| `dea4a3a` | Squad initiative and threat-aware routes |
| `ab6aeaa` | Campaign resolution and withdrawal |
| `ac07bfe` | Triage and veteran counter settlement |
| `8dcddb4` | Persistent terrain damage |
| `3b89edf` | Observed support fire and finite resupply |
| `5621d3d` | Graphical checks, HUD, casualty poses and formation round trips |
| `86eed68` | Reflections and two-hour endurance test |
| `14ea15f` | Hull obstacles, save validation and exit handling |
| `a5591de` | Physical exit, second engagement and retained equipment test |

The final documentation checkpoint adds this report. Across 42 changed paths, the main areas are `data/tactical`, `src/tactical`, `src/core/game_manager.gd`, `src/military`, the two tactical UI files, tests, the campaign capture driver and Godot script UIDs. The branch is local. The 43 original untracked files, including ten import files, and three stashes remain in place. No private files or captures were staged. Synchronize the Git branch separately from the existing private asset packages. Use matching Godot 4.4.1 and reimport on the receiving PC. The other computer was untouched.
