# Phase 2L | Campaign operations

## Integration

Work began at the clean f3f67bd merge of fe9a763 and a9ac17a. The new branch is feature/strategic-phase2l. Neither parent branch, staging worktree nor the three pre-existing stashes was changed. Phase 4 and 5 archives matched their supplied SHA-256 digests and extracted contents. The Phase 4 installer correctly rejected nine source files superseded in Phase 5. The Phase 5 manifest covered all those sources. The existing 463 base files and the missing motions.res were checked against the signed-off transfer hashes before adding the motion file with exclusive creation. The Phase 5 installer then installed and verified both geographic files, the combined base and source dependencies. Source hashes in that installer describe the integration checkpoint, so verify a fresh transfer there before applying gameplay changes. Private resources and captures are outside version control.

The path checker exempts only the specific external motions input and the shadow survey screenshot prefix in the two source files that consume them. The editor import produced dummy-renderer texture warnings. For local validation, use a writable per-test application data directory. Default sandbox log rotation failed before startup. Blender itself was not launched. Its bundled Python 3.13.13 handled local verification because the Windows Python aliases failed.

## Field command on Earth

Click a friendly marker to inspect it. Click again to cycle a stack. Ctrl-click adds or removes a formation. Gold rings show selection, cyan rings indicate support and orange rings indicate combat. The card describes the last selected formation. Organize opens the chain of command with the map selection. Headquarters summarize their subordinates without owning additional inventory.

Right-click land to order the selected units. Each order is validated separately. If some fail, the status line reports how many were accepted. Halt or Shift-right-click stops eligible units. Select one formation to intercept a wartime contact or return to its assigned field. The tactical wave selector shows the current wave number and total. A blocked attempt keeps its sector warning until a retry or field reload. The order, arrival and successful entry survive saves. Selection and warning messages are temporary.

## Play the first operation

1. Start as the United Kingdom. Open Diplomacy with D, choose France, and confirm Declare war. Existing scenario hostility alone grants no transport access.
2. Locate home staging. Open Forces with M. Raise a platoon with trained reserves, then deploy it near London. Select the existing line group and deploy near London too. Use Cycle to resolve stacked markers.
3. Select the line group. In Diplomacy choose France and dispatch by air. Resume the clock. The destination is a staging area near Paris. A deployed enemy must be present for battle. Enemy forces also mobilize on the hourly tick.
4. Open Battles and take control. Return to Earth to continue strategic management. In Forces open Chain of command. Create a battalion, Ctrl-select the two units and drag them to that battalion or use Assign. Confirm the change. A right-click menu offers locate, detach and rename.
5. Select the deployed platoon. Request support on the battle board or within the field. Repeat for other idle formations. In the field, select an arrived wave in the support list and choose West, Mid or East. A blocked sector leaves that wave pending. Waves can deploy in any order.
6. E opens the economy. The highlighted table column and sort order change by tab. Stock bars show storage utilization. Hover a row for context. Space pauses, Tab cycles overlays and Escape returns to Earth.

## Headquarters and operational assignments

In Forces → Chain of command, choose an echelon and Create HQ. Select the new HQ to rename it. Select units or commands, choose a higher headquarters and use Assign → Confirm move. Drag and drop uses the same confirmation. Detach returns a unit to independent command. The selected summary counts each leaf once even when its parent is also selected.

Select land on Earth before opening Forces for a Move or Defend assignment. Select an HQ, choose a mission and use Set mission to record intent. A caret identifies inherited orders. Inherit clears a local assignment. Hold keeps the branch in place after current orders. Reserve withholds the entire branch, including subcommands with local missions.

Dispatch explicitly issues a single batch to idle, deployed formations that share the selected command's effective mission. Move targets the selected point. Defend sends only units outside that administrative region. Support requests reinforcement through an active friendly battle and clears when that battle settles. Ordinary access, route, stock and retreat checks still apply. No automatic deployment, retries or replacement of existing routes occur.

Reserve and Release toggle the selected formations' individual designation. Reassigning a formation preserves that designation. A branch reserve order must be cleared at its source. Availability counts staffed, deployed, idle reserves outside engagements and pending waves. Travel and battle admission are checked at dispatch. Explicit map orders remain available.

## Authority and persistence

- GameState stores commands and bilateral treaties alongside formations in format 8. Absent optional maps default to empty for old saves. Use the new branch to play new saves. Earlier builds do not understand the new template or air transport.
- command_tree.gd keeps original format 8 level IDs and orders HQs from battalion through brigade, division, corps, army, army group and theater. Optional objective and reserve fields default to inherited intent and no individual designation. Headquarters own no inventory. Each node has one optional same-country parent of any higher rank. Strict rank progression prevents cycles. Batch changes validate all members before writing. Changing a parent never alters a route, field roster or unit position.
- New infantry platoons draw 40 people and four kits through the existing mobilization pathway. Legacy line, mechanized and mobile groups remain deployable leaves at their original strengths. They have not been decomposed into individual platoons. Splitting and merging physical stocks is restricted to idle reserves. Merging consumes the source ID. Active organizational transfers preserve IDs. The squad-level ammunition model is saved with tactical actors. There is no national ammunition ledger.
- Intercept engages contacts within 12 km or routes toward the closest eligible declared enemy within 150 km. Right-click a hostile marker for explicit targeting. The route ends at the last observed position. No continuous tracking or fog-of-war model is implied. New wartime contact with the player starts a field in the background. Travel in the air is excluded from land contacts. Tests that formerly assumed reserve interception now place existing opposing records on the ground.
- Each field keys waves by formation ID. The formation owns its HQ link, movement and inventory. The wave retains the scheduled arrival time (also the exact settlement time) and successful sector. Membership in participants marks deployment. Pass the formation ID as the third argument to deploy_support for multi-wave fields. The original red counter boundary stays fixed and subsequent roster slices follow deployment order. Older single-wave saves load with unknown historical sectors and zero for unavailable arrival timestamps. Land movement uses terrain, roads, readiness and supply. An already co-located unit can queue for entry. Cross-channel support uses the same paid air route if the battle is at a designated foreign landing site. The in-transit and arrived states are distinguished by the strategic target. Arrival does not spawn actors. The sector planner checks capacity, bounds, per-kind navigation masks, a connected approach, spacing and enemy proximity before appending counters. Road use influences navigation, with no mandatory road gate. Sandbox purchases stay separate.
- A declared war permits contested movement. The initial policy model supports one bilateral stance at a time. Trade exchanges limited food, steel or fuel against cash at the seller's price. Sanctions replace trade. Peace blocks further hostilities after active battles and movement are resolved, returning foreign forces to reserve. It does not settle occupied borders or model negotiations. Alliance and access share movement permissions.

## National decisions

national_policy.gd reads data/national_policy.json. The two non-selected simulated countries review funded recruitment, training, kit production, replacement priority, battalion organization, home deployment and wartime lift each hour. Nearby incursions take priority. Daily investment checks shortages, available labor, inputs and a cash floor through the shared construction transaction. The ordinary player construction permission check remains in effect. A separate funded fixture verifies investment because initial treasuries are low relative to construction costs.

The playable economies remain the US, UK and France. HQ nodes are organizational. Group maneuver orders, autonomous treaty negotiation, independent AI wars, strategic AI support waves, adaptive retreat and coordinated fronts remain future work. Aircraft, air defense, path risk, airport capacity and diplomatic consent are abstracted. Air transport uses straight-line progress between fixed hubs, disallows mid-flight halting and requires domestic staging within 25 km. Combat remains at the existing grouped-counter fidelity. The location is real. Local street layouts are procedural outside the installed regional coverage.

## Reference audit

Targeted, read-only inspection of local installations under D:/Games. Owner-reported inspection permission was used for design analysis. Cross-game redistribution permission was not assumed. No proprietary scripts, art, UI layouts or numeric balance tables were imported.

| Game and relative resource | Observation | Original Godot decision |
|---|---|---|
| Hearts of Iron IV interface/unitview.gui and countryarmyview.gui | Strength, command state and filtering are prominent | Selectable tree and aggregate inspection |
| Hearts of Iron IV common/units/infantry.txt and common/ai_strategy/default.txt | Manpower and supply are separate from decision priorities | Inventory-bearing leaves with separate policy data |
| Hearts of Iron IV interface/countryproductionlineview.gui | Production lines have dedicated management controls | Keep funded orders alongside trained reserves |
| Victoria 3 game/gui/budget_panel.gui and market_panel.gui | Summary indicators lead to detailed tab and tooltip information | Stock meters, shortage indicators and sorted tables |
| Victoria 3 game/gui/country_diplomacy_panel.gui and game/common/ai_strategies/00_default_strategy.txt | Regional context and baseline priorities are separate | Foreign report plus configurable hourly policy |

## Validation on primary PC

Local Godot 4.4.1 official 49a5bc7b6, OpenGL compatibility, RTX 3070 driver 616.56. Commands assume the repository root and imported resources.

```powershell
$g = (Resolve-Path .godot/runtime/*console.exe).Path
$env:APPDATA = "$PWD/.godot/phase2l"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
foreach ($mode in '0','1') {
    $env:FIELD_PORTABLE = $mode
    pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath $g
    if ($LASTEXITCODE) { throw "Regression in mode $mode" }
}
$env:FIELD_PORTABLE = '0'
& tools/run_national_checks.ps1 -GodotPath $g
foreach ($size in 'normal','large') {
    foreach ($script in 'tests/interface_test.gd','tests/concurrent_test.gd','tools/campaign_capture.gd') {
        & $g --path . --rendering-method gl_compatibility --script "res://$script" --quit-after 1200 -- $size
    }
}
```

Baseline passed 21 scripts and two smoke scenes. Expanded runner passed 23 scripts and both scenes in each asset mode. Focused reruns cover the final air support change. Captures under tools/reports use 1920 and 2560 suffixes for 1080p and 1440p. Review earth, command, diplomacy, economy, lift, paris, return and arrival. Scripted UI paths exercise controls and map input. Human usability, arbitrary panel combinations and prolonged play are unverified.

| Accelerated 72 strategic hours | Detailed | Fallback |
|---|---:|---:|
| Scenario wall seconds | 2.999 | 1.967 |
| 144 country reviews combined, ms | 6.242 | 6.639 |
| Sampled peak process working set, MiB | 476.7 | 214.2 |
| Sampled process CPU seconds | 3.969 | 2.922 |
| Process wall seconds including startup | 4.277 | 3.128 |

Single local samples, 50 ms process sampling. Includes three economies, paid transport, trade, war, automatic contact, persistent support in transit, safe deployment, an injected casualty, withdrawal, peace and reload. This fast-forward test advances strategic minutes directly and yields only periodically to physics. It does not represent 72 hours of real-time tactical combat or FPS.

The graphical two-field test at 1080p and 1440p respectively recorded 1.812 and 1.838 ms total for 20 focus changes, 62.80 and 62.32 ms combined background script time over 90 physics ticks, saves of 16.38 and 15.83 ms and reloads of 394.63 and 383.75 ms. The assertions passed. Both runs reported ten leaked OpenGL textures of 349,524 bytes each at shutdown even with delayed teardown. The separate campaign capture exited without those messages. No conclusion about continuous GPU growth follows from these logs.

The motion correction applies after mixing and before grip alignment in three poses. Over 20 samples per clip, minimum elbow-to-spine-segment distance changed from 5.8 to 13.7 cm for back, 6.6 to 14.8 cm for right and 10.7 to 16.4 cm for low_reload. This joint-distance proxy cannot certify all mesh intersections or first-person transitions. All 24 source clips remain intact.
