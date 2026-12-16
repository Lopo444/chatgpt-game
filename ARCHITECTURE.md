# Architecture

## Principles

- Maintain one authoritative game state.
- Separate simulation from rendering.
- Keep modules independent and communicate through documented interfaces.
- Prefer data-driven definitions and reusable resources.
- Implement the smallest complete slice before expanding a system.
- Avoid premature optimization and unnecessary dependencies.

## Project modules

| Module | Responsibility |
| --- | --- |
| `src/core` | Authoritative state, simulation clock, shared interfaces |
| `src/world` | Earth/world state, borders, territory, and strategic locations |
| `src/economy` | Production, markets, employment, trade, and government finance |
| `src/military` | Formations, equipment, manpower, logistics, and orders |
| `src/tactical` | Tactical battlefield and individual unit combat |
| `src/multiplayer` | Host-authoritative networking and synchronization |
| `src/ui` | UI controllers and presentation-only state |
| `src/data` | Data loading, validation, and lookup |
| `src/assets` | Asset registry and runtime asset access |

The `scenes/`, `assets/`, and `data/` directories contain Godot scenes,
import-ready assets, and data definitions respectively.

## Authoritative state

The authoritative state is owned by the core simulation and contains only
simulation data. UI, rendering, and networking must not become alternate
sources of truth.

Modules may expose read-only queries and explicit commands. A module must not
directly mutate another module's internal collections or resources.

The current implementation uses `GameState` as the sole authoritative state.
`GameManager` coordinates lifecycle and invokes `SimulationClock`.
`SaveSystem` serializes only `GameState` data.

Future subsystems must register through explicit interfaces rather than
creating another state owner. Deterministic command processing remains a
future requirement for multiplayer and replay.

## System communication

Preferred communication order:

1. A caller invokes a documented command or query on a subsystem.
2. The subsystem validates the command and updates its own state.
3. The subsystem emits a typed signal or event for interested consumers.
4. UI and rendering react to events or queries without mutating simulation data.

Do not use global singletons for unrelated module access. Shared services should
be explicit dependencies passed through a root coordinator.

## Update flow

Simulation update frequencies must be configurable. Strategic systems should
not run every render frame. Tactical systems may require a higher frequency,
but their update loop must remain independent of rendering.

The current strategic flow is:

```text
Render-frame delta
  -> SimulationClock fixed-step accumulation
  -> GameState time advance
  -> simulation_advanced event
  -> UI refresh
```

The strategic clock uses fixed 60-second steps and is independent of render
FPS. Tactical combat must use a separate real-time clock and must not consume
strategic speed settings.

The future command queue and subsystem update pipeline remain deferred.

## Save and load

Saving serializes authoritative `GameState` data, not scene nodes or UI state.
The current format is versioned and validated. Format 4 adds formations and migrates pre-4 placeholder references to reserves. Format 3 stores the full
economic state. Formats 1 and 2 remain loadable with explicit legacy economic
migration when static economic definitions are supplied.

## Multiplayer

The host owns the authoritative simulation. Clients submit commands, and the
host validates, applies, and synchronizes state or compact state deltas.

The transport and synchronization protocol remain unresolved. The design
must avoid trusting client-side state.

## Performance

- Use lightweight strategic representations.
- Keep per-frame work minimal.
- Configure update frequencies by subsystem.
- Reuse objects and resources where it reduces allocations.
- Serialize only authoritative state.
- Measure before adding complexity.

## Architectural invariants

Future changes must preserve these rules:

- `GameState` is the only authoritative game-state owner.
- `GameManager` coordinates lifecycle and services; it does not own gameplay
  logic.
- UI, rendering, networking, and future subsystems never mutate unrelated
  internal state directly.
- New systems use explicit commands, queries, and typed events.
- Dependencies flow through documented interfaces; circular dependencies are
  prohibited.
- Do not add global singletons for unrelated module access.
- Do not add dependencies or abstractions without a concrete current need.
- Equipment statistics and gameplay definitions belong in data, not scripts.
- Strategic and tactical simulation clocks remain separate.
- Simulation logic must not run uncontrolled per-frame calculations.
- Existing interfaces change only with a documented reason and focused tests.
- Refactors are excluded unless they are required to complete the objective.

## Implemented core boundary

The current core contains:

- `GameState`, the single authoritative simulation state.
- `SimulationClock`, a fixed-step strategic clock.
- `GameManager`, the lifecycle and subsystem coordinator.
- `SaveSystem`, explicit versioned serialization and validation.

The economic foundation contains:

- `EconomyData`, immutable JSON goods, industry types, and starting economies.
- `EconomySimulation`, coordinated scheduled economic updates and commands.
- `ProductionSystem`, deterministic resource allocation and hourly production.
- `MarketSystem`, deterministic daily market-price updates.
- `GovernmentFinance`, deterministic daily tax, spending, subsidy, and
  operating-cost updates.

Government finance pays mandatory obligations before discretionary spending.
If mandatory obligations exceed available treasury plus tax revenue, unpaid
mandatory obligations are recorded. If discretionary spending is unaffordable,
it is rejected and recorded as unmet rather than silently deleting it.

Economic state remains inside `GameState.economic_state`. No separate
authoritative treasury or inventory is created.

Economic quantities and money use fixed-point integers with a scale of 1000.
The production rule is:

```text
final_scale = min(
  capacity * efficiency,
  workforce_ratio,
  proportional_input_allocation,
  storage_limit_ratio
)
```

Input allocation is proportional across industries for scarce goods. This
keeps processing order from determining which industry receives scarce inputs.
Consumption and output are rounded down to whole fixed-point units.

Market adjustment uses:

```text
balance = (demand - supply) * 1000 / (demand + supply + 1)
adjustment = current_price * balance * sensitivity / 1000000
```

The result is clamped to each good's configured price bounds.

Economy updates are scheduled from the existing strategic clock:

- Production: every 3600 simulated seconds.
- Market: every 86400 simulated seconds.
- Government finance: every 86400 simulated seconds.

Production runs before market and finance updates at a shared timestamp.
Save format 4 stores persistent formations and the full economic state. Formats 1 and 2 remain loadable;
legacy basic economic records are migrated to a full economy when static
economic definitions are supplied.

The world foundation contains:

- `WorldData`, immutable country, coarse territory, country geometry, and
  regional Admin-1 definitions.
- `WorldSimulation`, validated world commands and queries over `GameState`.
- `StrategicMapView`, replaceable rendering for schematic territory markers.
- `GeographicProjection`, a simple longitude/latitude projection.
- `GeographicGeometry`, Polygon/MultiPolygon parsing and point selection.

The three map representations have separate responsibilities:

- Global view: country-level `geographic_regions.json` polygons, colored by
  political owner and outlined by military controller.
- Regional view: temporary schematic `territories.json` markers for debugging.
- Subdivision view: real `regional_territories.json` boundaries, using the same
  authoritative `territorial_control` records as other territory IDs.

Geographic data is loaded from `data/geographic_regions.json`. Coordinates use
EPSG:4326 with `[longitude, latitude]` order. The projection preserves
longitude and latitude as map coordinates; inverse conversion is available.
Longitudes wrap to the [-180, 180] range.

Regional data is loaded from `data/regional_territories.json`. It uses
schema version 1, a `regions` array, and stable IDs such as
`region_usa_california`. The array is normalized to a dictionary for lookup.
Each region has a parent country, source feature metadata, initial
political owner, initial military controller, terrain status, representative
point, reciprocal neighbors, and GeoJSON geometry.

Each region has a stable identifier, country identifier, territory references,
terrain classification, neighbor IDs, representative point, and GeoJSON
Polygon/MultiPolygon geometry. Static geometry remains outside `GameState`.
Runtime owner/controller state remains in `GameState`.

`WorldSimulation` emits structured territorial-change events. The UI never
mutates territory dictionaries directly.

The game manager invokes the clock from `_process`, but the clock accumulates
real elapsed time and emits fixed strategic steps. Tactical battles should
use a separate real-time clock and must not consume strategic speed settings.

The current state uses explicit dictionaries and typed reference arrays.
Nested gameplay data is serialized only through `GameState.to_dictionary`.

World definitions remain outside `GameState`. Runtime ownership and control
remain in `GameState`. Save format 4 preserves formations, the selected country,
territorial runtime state, and economic state.

Regional IDs are added to the same `territorial_control` dictionary as
coarse territory IDs. No second authoritative state or save system is created.

Economic UI and rendering query `GameManager`. They never mutate economic
state directly.

`StrategicMapView` caches parsed geographic geometry during configuration.
It redraws only after input or a territorial-change event. It supports global
country geometry, the existing schematic mode, and real regional subdivision
geometry.

## Strategic Earth and formations
The default global renderer and current save migration are documented in docs/architecture/EARTH.md. The earlier geographic_regions.json polygons remain for legacy region definitions. Earth uses Natural Earth 1:10m imagery derived from polygons and a separate Admin-1 vector index. Only the six original administrative records have mutable control.
