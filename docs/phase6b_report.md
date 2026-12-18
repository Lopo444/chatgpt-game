# Asset Phase 6B · Armored vehicles

Local implementation for the tactical game on the RTX 4070 PC, 17 December 2026. The playable changes are in the existing RTS scene. All tuning below describes game mechanics. No new claim about real equipment is implied.

## Play the changes

Select a friendly Abrams or Leopard in the tactical scene. Issue a move order on a slope, zoom in to see the running gear, then switch to direct control. The same tank, inventory and targeting rules apply in both modes.

| Input | Result |
| --- | --- |
| V | Switch between direct control and RTS. Escape also leaves direct control. |
| W A S D | Request travel relative to the camera. S reverses. Release to brake. |
| RMB drag or Q / E | Turn the view. Aim with the cursor and hold LMB to fire once aligned. |
| I while controlling a tank | Toggle between chase and roof view. |
| L | Open or close the hatch. Opening raises the camera and exposes the commander. |
| 1 / 2 / 3 / 4 or crew buttons | Driver, gunner, commander and loader. At rest, stand down an integral member, recall a surviving one or dismount a field replacement. |
| N | At rest, assign the nearest eligible friendly infantryman to a vacancy, then to an integral station if all are occupied. A soldier 4.8–9 m away approaches first. Press N again at the hull. |
| O | Dismount roster members at clear nearby positions. If an exit is blocked the soldier stays aboard. |
| P | Repair one fault when stopped with suppression at or below 10% and a spare available. |

## Vehicle simulation

- The fixed simulation step controls heading, speed and signed travel. Each belt integrates actual longitudinal displacement plus or minus half the gauge times heading change. A pivot runs the belts in opposite directions. Collision recovery cannot inflate the odometers. The capture measured 5.915 m per side after 110 steps at 60 Hz. Over the next 44 steps the left side traveled 4.905 m and the right 2.399 m.
- A local Godot conversion separates 14 road wheels, two sprockets and two idlers per tank, eight Dragoon wheels and one original lid on each tank. All five mesh splits accounted for every source index. Belts use independent texture offsets. A surface check confirmed negative longitudinal UV gradients on both sides on each tank. The offsets approximate the source texture repeats. There is no individual link physics.
- Within 60 m, the renderer rotates each wheel and samples terrain under the supports. It limits support displacement to 37 mm on tanks and 112 mm on wheeled vehicles. Moving terrain updates are spaced by at least 85 ms. Smoothed hull pitch, roll, acceleration and cornering use the same motion. A failed spring lowers and leans the hull. Far vehicles reuse the unsplit hull. Stopped wheels skip continuing transform work once settled.
- The existing grid, clearance checks, obstacle avoidance, terrain heights, road and bridge multipliers and water exclusion still govern routes. Grade reduces grip and uphill speed. Local grade limits are 0.52 for tanks and 0.44 for carriers. The contact sweep uses the simulation delta. The terrain service has no independent mud, dirt or rubble mobility tags here. No extra surface classes were inferred from textures.
- Stabilization stores world yaw and pitch independently of chassis motion. Traverse and elevation are bounded. A tank waits for both angles to align within 0.045 radians, including an elevation feasibility check. Existing hit rolls, armor aspect, ammunition and cooldown remain authoritative. The firing event moves the gun along its local axis, drives the muzzle flash and starts recovery. In the recorded shot the chamber went from one to zero, with 24 rounds still in reserve.
- Both families use the same Line and Guard data. Guard retains skirts, 1.12× armor and 0.88× pace. It now has 1.14× inertia and 1.08× tracking with an operational sight and commander. It uses the same gun and ammunition budget. Dragoon demonstrates steering, separate wheel phases and a jammed, canted wheel. BTR uses shared wheeled movement and damage without a new wheel mesh conversion.

## Damage and recovery

The existing damage calculation feeds directional component faults. Repeated qualifying flank or rear hits can disable tracks or engine. Repeated frontal hits can lock traverse and then disable the gun. A disabled weapon cannot consume ammunition. Mobility loss darkens the hull and belts and can emit a bounded near-camera plume from the field effect pool. A second qualifying side or rear hit on a wheeled carrier can disable a wheel. Additional damage can affect suspension.

A tank side hit of at least 17% of maximum health can damage suspension. A surviving hit of at least 22% can remove a crew member according to aspect or hatch exposure. These are deterministic abstractions. Repair spends the existing single spare on one failure, wheel, suspension or lesser fault in priority order. A repair can restore mobility while leaving degraded drive performance. It cannot restore casualties or refill supplies.

## Personnel, hatches and camera

Each tank starts with four integral station identities scoped to that vehicle. A vacant driver prevents normal travel. A vacant gunner blocks aim and firing. A missing commander slows tracking. A missing loader pauses the reload clock. Integral personnel can stand down and suffer persistent losses. They have no separate field infantry counters to dismount. A real replacement retains its positive tactical ID, loadout and health. Mounting removes the soldier from normal selection and collision. A casualty removes that same person from the roster of survivors.

Boarding checks distance, team, deployment, possession, shelter and line of access. The last step is a short presentation transition. Normal exit checks terrain, bounds, obstacles and nearby units. Destruction uses the existing emergency unload and shock path. If all emergency exits are obstructed the last resort is the vehicle position. Existing passenger and cargo controls remain available on carriers. No climbing animation or extra strategic personnel were added.

The tank lids rotate on measured roof edges. The opening has a dark recess. Neither inspected tank had a usable furnished compartment. The crew view is a raised external view over the turret with a hatch-dependent eye height. It does not simulate individual seat interiors, optics or a view through armor. Silhouettes and ground contact can show small gaps on abrupt changes in grade because the continuous belt mesh remains rigid. Team and selection discs may show through wheel gaps.

## Performance

Local Godot 4.4.1 stable, OpenGL Compatibility, NVIDIA RTX 4070, driver 621.47, VSync disabled. The existing scale runner used the huge map with 88 garrison buildings. The reference is the tuned 6A row for each scenario. Each column reflects one run per configuration. Peak memory is the sampled process working set in MiB, including engine and assets. It does not measure dedicated video memory.

| Actors and run | Resolution | Seconds | FPS 6A → 6B | Change | p95 ms 6A → 6B | Peak MiB 6A → 6B |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 72 standard | 1920×1080 | 15 | 427.50 → 408.29 | −4.5% | 3.755 → 4.239 | 494 → 552 |
| 150 mixed | 2560×1440 | 15 | 193.16 → 184.26 | −4.6% | 8.073 → 9.416 | 508 → 571 |
| 300 infantry-heavy | 1920×1080 | 60 | 150.11 → 140.61 | −6.3% | 12.639 → 13.353 | 562 → 623 |

The largest relative p95 increase was in the mixed run. Average draws rose from 3,132 to 3,287, accumulated visual updates from 0.762 to 1.091 seconds and motion work from 0.482 to 0.777 seconds over the 15-second sample. The near geometry and additional movement work are consistent with this cost. The extra 58–63 MiB also reflects keeping the original and split geometry available. The 300-actor run adds infantry to the normal force and uses the runner's legacy route setting. It is not a 300-tank stress test. Combat outcomes and paths vary, so these comparisons cannot isolate the cost of each feature. The observed maximum frame times were 45.8, 49.5 and 56.9 ms respectively.

## Validation and reproduction

The final foundation runner returned zero in both modes. Each pass included two scene startups and 25 test scripts, for 27 checks per mode. The unchanged strategic negative tests deliberately log rejected saves and invalid data. No vehicle test errors were logged. The optional generator warnings are for existing fallback resources.

- `tests/vehicle_test.gd` checks phase, opposite tracks, rest, rotation, suspension, slope response, braking, distance bounds, turret slew, elevation, recoil, driver and weapon restrictions, assignment, casualty, exit, loader and commander loss, hatch, wheel damage, repairs, Guard tuning and field restoration. It rejects duplicated identities and missing rider links. Full-resolution graphics require the matching private art.
- A field snapshot was restored into a new scene with the same passenger ID, driver station, open hatch and signed odometers. Existing checks exercise legacy kit defaults, compromised weapons, inventory, transport, combat, hierarchy, strategic Earth, concurrent engagements, reinforcement and motion. Snapshot state excludes transient animation and held input. The roster test uses field snapshots rather than a manual campaign playthrough.
- The capture harness drives the tactical scene through fixed steps on a sector map, with selected camera poses and manual effect advancement. Fifteen 1920×1080 stills cover rest, motion, turning, tracking, fire, damage, boarding, dismounting, two hatches, crew view and Dragoon. Captures are scripted observations. They do not establish continuous contact across all maps or frame pacing in every battle.
- The private delivery folder on the 4070 PC contains `inspection.html`, `captures/`, detailed and portable logs (`6bsuite0.log` and `6bsuite1.log`), capture and conversion logs, hashes, CSV comparisons and raw benchmark logs. Open the gallery alongside the captures directory. Arrow keys navigate and clicking a frame opens the original.

### Local setup on an authorized checkout

Use the existing Phase 4–6A private pack and the same Godot version. Run the following in PowerShell at the project root. Import first. The converter leaves existing caches in place. Only use its explicit `-- replace` option for a deliberate rebuild from the same sources. A different source mesh needs new bounds and a visual check.

```powershell
$engine = 'C:\Godot\Godot_v4.4.1-stable_win64_console.exe'
& $engine --headless --editor --import
& $engine --headless --script res://tools/bake_running_gear.gd
& $engine --windowed --resolution 1920x1080 --disable-vsync --script res://tools/vehicle_capture.gd
```

For repeat testing, use an isolated Godot user profile and run `tools/run_foundation_checks.ps1 -GodotPath $engine` under PowerShell 7 with `FIELD_PORTABLE` set to 0 and then 1. For benchmarks set it back to 0 and run `tools/run_scale_checks.ps1 -GodotPath $engine -Scenario standard`, then repeat for `mixed` and `large`. The local test profile used a portable engine and separate settings directory.

## Assets and Git

The checkout is `C:\workspace\asset_game` on `feature/asset-phase6`. Work began from clean commit `2dda851`. No remote publication or primary-PC work was performed.

| Commit | Scope |
| --- | --- |
| `2320682` | Chassis data, persistent simulation and local mesh conversion |
| `89fb888` | Roster and controls, presentation, collision and failure recovery |
| `4fe544a` | Vehicle regression tests and graphical capture harness |

The documentation commit follows the three implementation commits. The local delivery's `commits.txt`, `changed-files.txt` and `git-status.txt` give the final head, exact paths and status. Code changes cover tactical data, the unit, kit, carrier, command, field, display and HUD scripts, two new simulation and presentation scripts, two tools, one test and their Godot identifiers. The report is the only documentation change.

Local Blender 5.3.1 was used to inspect connected geometry and determine pivots. Its extension cache could not be written, but the imports and measurements finished. The runtime meshes were built in Godot from the original private GLBs. The existing source archives and attribution remain in place. The extra Abrams and Bredley archives lacked confirmed integration permissions. No content was imported from them or from Foliage. The final integrity check matched 464 base files, two geography files and two building dependencies against the existing manifest.

The three derived resources are ignored under `assets/local_detail/mechanics/`. They are installed on this PC. Git alone transfers the code and report. Another authorized checkout needs the private pack and a local conversion to see the moving geometry. Without it the simulation can run with simpler visuals. Keep the derived meshes and captured imagery private. The next useful optimization is profiling the mixed scenario with near geometry alternately enabled and disabled, followed by uneven terrain contact checks at the detail transition.
