# Campaign engagements

Fresh Phase 6D.1 campaign sites use the 2 km sector preset. The active record and persistent terrain changes retain map size. Records without it use the original small battlefield. Route scheduling stores the cohort and an optional route slice, defaulting to zero. Campaign outcomes use operational withdrawal and combat effectiveness. See [deployment and field validation](../phase6d1_report.md) and [the Phase 6E handoff](../phase6e_handoff.md).

Phase 2J adds transport, finite field supply, repairs, terrain routing and eye control. See docs/architecture/MECHANIZED_OPERATIONS.md for controls, compatibility and test results. Older phase entries below are historical.

Phase 2I adds optional per-counter kits and AI timing in format 8. See docs/architecture/FIELD_CONTROL.md for ownership, issue and settlement.

## Play

Deploy a group on friendly land, give it a destination and let the strategic clock advance at least one minute. Keep the marker selected and press Intercept. A nearby opposing deployed group takes precedence. With domestic-only access, the normal prototype scenario commits the first available opposing reserve at the selected formation's position. This is an opt-in scenario, not an invasion or diplomacy rule.

The selected formation controls blue. Use left-click or drag to select, right-click for orders, G for attack-move and H for stance. Return to Earth leaves physics running and gives idle units objective orders. Rejoin battle restores manual control and resumes the clock. Pause on Earth freezes both clocks. Strategic speed does not accelerate tactical physics. Save on Earth. Load returns to Earth paused.

## State and outcomes

GameManager owns a registry of CampaignField nodes, each hosting res://scenes/tactical/rts_demo.tscn in an isolated SubViewport. The viewport stops rendering while hidden. Its tactical scene continues to tick without a second battle simulator. GameState holds the engagement identity, participants, location, seed, roster and serialized field snapshot. The snapshot is refreshed before manager saves. Raw GameState serialization alone does not capture live field progress.

A counter groups up to five rifle squads or two vehicles. Both participants are locked against new orders. The reserve is committed without changing its deployment location. Campaign restart and reinforcement shortcuts are disabled. Elimination or objective ticket loss ends play. An objective advantage drains 0.38 tickets per second per excess objective. Equal control drains 0.06 from both sides and simultaneous exhaustion draws. No elapsed-time cutoff applies. A destroyed counter removes its recorded equipment. Personnel losses use its share of equipment counts as a provisional approximation. Supply and readiness decrease. A decisive result updates occupation separately from sovereignty. Existing territorial control records also receive the military controller. Political ownership stays unchanged. The last summary persists after settlement.

Format 7 migrates the single format 6 engagement under battle_campaign. Formats 1 through 5 load without a live battle. Snapshot data includes positions, paths, targets, HP, cooldowns, suppression, stances, random states, objectives, tickets and command points. Camera, selection, transient physics, path reservations and AI scheduling are not reproduced exactly.

## Verification

Run the foundation suite. For a full unattended battle after a mid-battle reload, run the configured local Godot executable with:

```
--headless --fixed-fps 60 --path . --script res://tests/engagement_test.gd --quit-after 11500 -- --autoplay
```

The standard suite forces a controlled elimination to verify reconciliation and territorial control. Optional autoplay uses normal tactical decisions. A graphical test captures tools/reports/battle.png.

## Concurrent play

The Battles panel lists the active records, participants, tickets and elapsed time. Use Locate to return to the site, Take control to intervene, or Next battle in the field to cycle. Returning to Earth delegates all battles. With both groups deployed, start a second Intercept by selecting the other moving marker. One country currently has two available groups. Do not expect a third free group after committing both.

Select a separate deployed idle group before opening Battles to reinforce. Only the initiating country can commit one additional group. The normal route, stock and arrival rules apply. Pending support is locked. If the engagement ends before arrival the manager attempts to halt support at its current position. Arrived counters append after the original two rosters. Their losses debit their source formation. Withdraw concedes the field and returns surviving initiating groups to reserve at reduced readiness. There is no retreat path simulation yet.

GameState.battles holds records keyed by monotonic battle_field_N IDs. active_battle_refs preserves display order. The engagement getter and battle_host pointer are compatibility views only. The last 40 results are retained. Snapshots, pending dispatch and occupations serialize via GameManager.save_game. AI fields keep independent physics worlds but disable viewport rendering, input and tracers. Memory and physics costs scale with live fields. Only the focused field renders.

Campaign relations in data/campaign_relations.json are fictional scenario settings. Home deployment is mandatory. Allied land permits transit and destinations. Neutral and hostile transit are blocked. Different hostile groups within contact range are eligible for Intercept. Reserve interception is still the usual way to start a battle. This is not a declaration or invasion system.

## Concurrent benchmark

Run tests/concurrent_test.gd with --headless --fixed-fps 60 --quit-after 11500 -- --autoplay to finish both engagements and then reload the pair for withdrawal and wave tests. For the rendered board capture use --fixed-fps 60 --disable-vsync without --headless. Measurements include the static allocator delta from two fields, focus dispatch excluding first-frame rendering, and 90 physics frames with both fields delegated.

Format 8 persists structure integrity and occupancy reservations by deterministic obstacle and unit index. Existing field snapshots without a layout flag use legacy generation. Fresh fields include building and rock blockers. Completed histories retain participant IDs after disbandment. New reserve IDs use monotonic national serials. Strategic minutes run independently of tactical physics. See DEVELOPMENT_STATUS.md.

## Phase 2H

Standalone purchases spend scenario command points on acceptance, then delay delivery at the south edge. Only one order can be pending. The campaign HUD uses GameManager.reinforce exclusively. No scenario points enter the campaign inventory.

The field issues entrance paths and reserves capacity before arrival. A unit is seated only after reaching the entry radius with acceptable suppression. Seated units stop moving, use an opening anchor, retain their logical identity and receive an exposure modifier. Misses against occupied positions can degrade the structure. Exit, movement, death and collapse release capacity. Optional door and inside fields extend the format 8 unit snapshot. Existing reservations without these flags stay reservations. Generated road visuals use a terrain material pass sharing the terrain triangles and route rectangles.
