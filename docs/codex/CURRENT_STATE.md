# Current State

Phase 2L adds a command tree, funded international movement, real contacts, sector entry and hourly national reviews. See docs/architecture/STRATEGIC_OPERATIONS.md for controls, save compatibility, verification and measurements.

Phase 2K keeps the canonical tactical scene and format 8. See docs/architecture/TACTICAL_SCALE.md for simulation cadence, squad planning, profiling, measured limits and the local benchmark commands.

Phase 2J adds transport, finite field supply, repairs, terrain routing and eye control. See docs/architecture/MECHANIZED_OPERATIONS.md for controls, compatibility and test results. Older phase entries below are historical.

Phase 2I keeps format 8. Read docs/architecture/FIELD_CONTROL.md first for current tactical behavior. Combat, concurrent and mobilization tests cover the changes.

## Phase 2H
Earth overlays, docked management, terrain picking, tactical HUD, scenario purchases, campaign support and occupancy are integrated. Format 8 remains active. Start at DEVELOPMENT_STATUS.md. Use src/ui/field_hud.gd and tests/field_play_test.gd for tactical controls. Phase notes below are historical.

## Phase 2G
Start with [development status](../../DEVELOPMENT_STATUS.md) and [asset handoff](ASSET_HANDOFF.md). Format 8 supersedes older notes. Earth uses src/world/strategic_map_view.gd. Dynamic reserves, prepaid production, replacement delivery and military spending use GameState.depots. Use GameManager.save_game to capture running fields and playback. Earlier phase entries below are historical.

The project contains a strategic Earth prototype and one canonical tactical RTS demo. Tactical systems include free camera, selection, movement, collision, A* routing, reservations, formation compression, auto-fire, fire stances, objectives, reinforcements, procedural battlefield generation, terrain services and directional accuracy cover. These are prototypes and require profiling and consolidation.

## Source of truth
- Tactical scene: `res://scenes/tactical/rts_demo.tscn`
- Tactical controller: `res://src/tactical/rts_demo.gd`
- Unit controller: `res://src/tactical/tactical_unit.gd`
- Navigation: `res://src/tactical/tactical_navigation.gd`
- Generation: `res://src/tactical/generation/`
- Strategic globe: `res://src/world/earth_globe.gd`

## Critical known risks
- Procedural scripts have historically suffered from mixed indentation and text-patch corruption.
- Large/huge map costs are not benchmarked.
- Tactical-to-strategic results are not authoritative yet.
- Save migrations are scaffolded, not integrated into gameplay.

## Stabilization baseline
The canonical scene initializes battle_catalog.gd before spawning. Unit and primary weapon definitions own runtime health, movement speed, clearance, range, damage, cooldown and base accuracy. The vehicle definition preserves the original 250 HP. Suppression and penetration fields are not fully integrated. Mixed waves use reinforcements.json. Pause freezes cooldown and prevents purchase. Simultaneous elimination is a draw.

Run the foundation checks under PowerShell 7. tests/tactical_test.gd reports synchronous startup and median of three grid rebuilds per size in microseconds. Compare on the same host. These timings exclude rendering and sustained simulation. The grid rasterizes obstacle bounds and preserves circular clearance. Test fixtures compare against exhaustive occupancy.

## Earth
The default strategic screen now uses the Natural Earth 1:10m tiled atlas. See docs/architecture/EARTH.md for data rebuild, location contracts, benchmarks and limitations. The existing 1:110m definitions still supply campaign region references. The standalone globe is experimental.

## Phase 2B and 2C
Earth uses 4,596 Admin-1 features for vector picking and regional outlines. Campaign formations in GameState use save format 4. See docs/architecture/EARTH.md and tests/operations_test.gd. No live engagement or inventory reconciliation yet.

## Phase 2D
Save format 5 supersedes format 4. See docs/architecture/ROUTING.md. Domestic orders use bounded grid routes, aggregate supply and readiness. Proximity emits candidates only. The geographic location handoff remains available.

## Phase 2E
One active campaign battle can continue behind Earth and resume after a format 6 save. See docs/architecture/ENGAGEMENTS.md. Use GameManager.save_game to refresh the live snapshot.

## Phase 2F
Format 7 and concurrent field management supersede the single-battle limit. See docs/architecture/ENGAGEMENTS.md, tests/concurrent_test.gd and data/campaign_relations.json.
