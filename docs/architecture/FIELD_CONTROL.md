# Tactical field control

Start the standalone field at res://scenes/tactical/rts_demo.tscn. In campaign, raise a mechanized formation through Forces and deploy, move and intercept as usual. Select a battle from Earth. Campaign counters come from locked inventory. Command-point purchasing is scenario-only.

## Play

- Click or box-select. Click a roster ID to isolate one actor. Right-click to move or attack. T selects attached squad mates. J detaches or rejoins. U assigns infantry in the selection to the first selected soldier's squad. Z changes order spacing.
- Ctrl + 1–9 assigns the available selection to a control group. Shift + 1–9 or a numbered button below the minimap recalls it without changing orders. Unavailable members are skipped. Groups are local to the current battle session and do not change tank station or first-person equipment shortcuts.
- C cycles standing, crouched and prone. L toggles walking. Y swaps rifle and pistol. R starts a partial reload or cancels an infantry reload without moving ammunition. Empty magazines reload automatically if reserves remain. Reloading locks weapon changes and firing.
- V takes the selected infantryman directly into first person. Mouse movement looks, RMB aims and LMB fires. WASD moves, Shift sprints forward, Ctrl crouches and Z goes prone. M cycles the selector and 1–9 select issued equipment. K requests squad follow. V returns to the previous command camera and restores all still-available units in the previous selection. Other squad members keep their existing orders during possession. Losing the controlled unit also returns to command and reselects available squadmates. Esc pauses or resumes. Focus loss and pause release the cursor. Armor starts in chase view and tanks retain I for crew view.
- F6 cycles squad autonomy modes. The selected lead's task, objective, movement and nearby contact reports appear at right. See the [current controls, equipment and test results](../phase6d1_report.md).
- After capture, Autonomous squads can leave a security element and continue toward unsecured objectives. Local threats, low readiness or defensive orders can keep them nearby. Assist stays within the assigned capture area. Stop switches selected troops to Direct and holds their position. Operational withdrawal takes priority.
- Standalone starts paused. Space starts or pauses it. F5 reloads the standalone scene. In campaign use strategic time controls.

## Authority and limits

DirectInput handles foreground events and passes intent to CommandMode. TacticalUnit owns movement and firing. Loadout owns pools, timers, posture, squad and hull heading. Format 8 accepts older field snapshots without kits and initializes their issue once on reconstruction. Restored counts are integers. Possession, camera and immediate input are transient. Infantry kit snapshots include the selector per weapon, remaining burst, AI volley and recoil recovery. Older kits default to semi. Targeted and point-fire shots enter the same Phase 6D ballistics simulation. The visible streak and contact effects never own damage.

A formation's issue fraction is supply / 1500 capped at 1. Settlement retains the single 1500 supply charge. No ammunition production chain or individual round return to the depot. An infantry actor in campaign can account for five squad kits, a vehicle actor for two vehicles. Tactical IDs are field-local. Casualties still use counter weights. Old depots start with zero of the new items.

Dragoon and BTR are separate inventory, production, deployment and loss IDs. The carrier has no embarkation mechanic. Abrams and Leopard remain tank appearances. Hull direction affects protection. Damage slows steering vehicles and affects firing cadence. Posture changes speed and hit chance with scaled silhouettes pending authored animations. No new private assets.

FieldOrders visits one of four cohorts every half second. It chooses objectives, spacing, regrouping, cover, standoff and withdrawal. Hidden fields retain full movement and combat, disable viewport rendering and suspend character animation. They still retain scene and physics memory. This is local coordination without a theater planner.

## Reproduction

Run tools/run_foundation_checks.ps1 normally and with FIELD_PORTABLE=1. combat_test runs a 180-second fixed-step logic stress test by calling the physics callback. It is not a wall-clock rendering benchmark. concurrent_test exercises two live fields, focus changes and persistence during reload. mobilization_test checks independent production and settlement.

Run the local Godot executable with --path . --disable-vsync --script res://tests/combat_benchmark.gd -- normal and repeat with large. The script stages 72 actors in contact and requests a Dragoon. It captures squad, possession, contact, combat, vehicle and doorway views under tools/reports. Frame intervals come from frame_post_draw for 15 seconds excluding image capture. Shot counts infer depletion of current weapons. Orders include route computation. Visual timing covers the presentation script only, excluding engine animation and GPU skinning.

| RTX 3070, Godot 4.4.1 Compatibility | Mean / p95 ms | Frames | Process peak MiB | CPU seconds / wall seconds |
| --- | --- | --- | --- | --- |
| 1920 x 1080 | 7.16 / 9.97 | 2097 | 480 | 23.86 / 22.59 |
| 2560 x 1440 | 8.00 / 10.19 | 1876 | 526 | 27.14 / 24.96 |

Process measurements sample the non-console executable every 250 ms including startup and screenshots. Both runs depleted 320 rounds. Total orders / navigation / visual updates in ms were 4.66 / 2.04 / 56.82 and 4.85 / 2.08 / 59.34 respectively. These single runs precede the final hidden-field animation and reinforcement grouping fixes. They do not measure a long campaign or RTX 4070.
