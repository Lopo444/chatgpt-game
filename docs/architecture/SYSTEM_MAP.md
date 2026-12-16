# System Map

| System | Canonical path | Responsibility | Must not own |
|---|---|---|---|
| Strategic globe | `src/world/earth_globe.gd` | Geographic selection and presentation | Tactical combat authority |
| Tactical battle | `src/tactical/rts_demo.gd` | Battle orchestration and orders | Unit art assets |
| Tactical unit | `src/tactical/tactical_unit.gd` | Unit runtime behavior | Strategic economy |
| Navigation | `src/tactical/tactical_navigation.gd` | Routes, reservations, clearances | Combat damage |
| Generator | `src/tactical/generation/` | Deterministic map construction | Persistent strategic state |
| Contracts | `src/contracts/` | Stable request/result DTOs | Rendering |
| Save | `src/save/` | Versioned persistence and migrations | Gameplay decisions |
| Diagnostics | `src/diagnostics/` | Counters and reports | Balance authority |

## Runtime wiring
The canonical demo owns one battle catalog (src/tactical/battle_catalog.gd). It resolves definitions through DefinitionLoader and AssetRegistry before handing validated records to unit setup and navigation. Only declared placeholders can be absent. Present unit visuals require Node3D roots without root physics and named Node3D sockets. The tactical unit owns collision. The existing standalone aircraft scene has its own physics and is not a drop-in visual.

GameManager uses src/core/save_system.gd for strategic persistence. src/save/ remains scaffolding. Battle results are local and do not mutate the campaign.

StrategicMapView owns Earth interaction and EarthAtlas handles tile queries and presentation. The campaign entry scene is scenes/main.tscn. See EARTH.md for the geographic contract.

GameManager validates strategic orders through WorldSimulation.subdivision_at. GameState owns formations and settles arrivals. src/military/formations.gd computes progress. src/ui/formation_layer.gd presents the roster and routes. SaveSystem writes format 5. LandRoutes builds local A* grids. See ROUTING.md. AdminIndex reads local Natural Earth polygons independently of rendering.

Phase 2E supersedes the local-only tactical outcome and format 5 notes. GameManager coordinates campaign_field.gd, engagement.gd and format 6 persistence. See ENGAGEMENTS.md.

Phase 2F uses GameState.battles and GameManager.battle_hosts keyed by ID. BattleBoard is a read-only presentation with explicit manager commands. Format 7 persists pending support, occupation, active fields and recent results.
