# Development Status

## Current state

The repository contains a core framework, geographic world-simulation
foundation, and economic simulation foundation.

Completed:

- Godot 4.4-compatible project configuration.
- Central authoritative `GameState` with placeholder countries, economy,
  military formation references, territorial control, battle references, and
  settings.
- Fixed-step strategic simulation clock with pause and 1x/2x/4x/8x speeds.
- Central `GameManager` lifecycle for new games, loading, saving, settings,
  and simulation coordination.
- Versioned save system with three slots, JSON validation, and atomic
  temporary-file replacement.
- Main menu, settings, save/load slot selection, and placeholder strategic
  screen.
- Simulation date display and strategic speed controls.
- Focused core framework tests for state, clock, saves, invalid files, and
  game manager initialization, time advancement, and pause behavior.
- Concise AI task contract and repository-wide search limits.
- Small-team Git, pull request, review, conflict, and commit conventions.
- Lightweight validation matrix for project, GDScript, resources, saves, and
  performance.
- Blender-to-Godot asset directory and naming/export workflow.
- Architecture invariants protecting authoritative state and module boundaries.
- Fixed-step clock pause/unpause consistency and invalid-speed rejection.
- Explicit return-to-main-menu lifecycle deactivation.
- Explicit save-state schema validation.
- Save overwrite round-trip test.
- Godot source-script UID tracking policy.
- Data-driven country and territory definitions for USA, GBR, and FRA.
- Explicit political-owner and military-controller commands and queries.
- Structured territorial-change events.
- Country selection before new game and controlled-country display.
- Schematic interactive strategic map with panning, zooming, territory
  selection, political-color fills, and military-controller outlines.
- Save format 2 with explicit version-1 compatibility.
- Focused world initialization, command, event, selection, and save/load tests.
- Natural Earth 1:110m USA/GBR/FRA geographic regions with source metadata.
- Polygon/MultiPolygon parsing, holes, projection, inverse projection, and
  longitude wrapping.
- Global and regional strategic map modes with cached projected geometry.
- Geographic data, projection, selection, and diagnostic tests.
- Natural Earth 1:10m Admin-1 regional territories for USA, GBR, and FRA.
- Reciprocal shared-boundary neighbor validation and regional data integrity
  tests.
- Regional political ownership and military-control commands.
- Regional save/load preservation and format-1 compatibility tests.
- Subdivision map mode with cached geometry and fit-to-country camera.
- Regional benchmark for load, preparation, lookup, and selection.
- Data-driven 12-good and 12-industry economic definitions.
- Fixed-point hourly production, proportional input allocation, and workforce
  allocation.
- Daily market price updates and government finance updates.
- Transactional industry construction with duplicate-request protection.
- Economic management UI with inventories, markets, production, shortages,
  employment, and construction.
- Save format 3 with explicit format-1/2 economic migration.
- Economic tests for production, labor, markets, finance, construction,
  timing, save compatibility, malformed state, and benchmarks.

Not implemented:

- Detailed world simulation.
- Advanced economy gameplay beyond the current production/market/finance
  foundation.
- Military simulation gameplay.
- Tactical combat.
- Multiplayer.
- General-purpose data schema and loader framework.
- Asset registry.
- Production-grade save backup/recovery.
- Automated CI and release automation.
- Git LFS configuration.
- Detailed Earth geography, political borders, and 3D globe rendering.

## Validation baseline

The project must open with Godot 4.4.1 and the main scene must start in
headless mode.

The project is validated with the official Godot 4.4.1 stable binary.

Validation performed:

- Editor/project initialization: passed.
- Main scene headless start: passed.
- Core framework test script: passed.
- World simulation test script: passed.
- Geographic foundation test script: passed.
- Regional geography test script: passed.
- Economic simulation test script: passed.
- Git whitespace check: passed.

The test script is run with:

```bash
godot --headless --path . --script res://tests/core_framework_test.gd
godot --headless --path . --script res://tests/world_simulation_test.gd
godot --headless --path . --script res://tests/geographic_foundation_test.gd
godot --headless --path . --script res://tests/regional_geography_test.gd
godot --headless --path . --script res://tests/economic_simulation_test.gd
```

One local regional diagnostic run measured:

- Geographic data load: 83882 µs
- Geometry preparation: 4550 µs
- 10,000 region-ID lookups: 20500 µs
- 1,000 point-in-region selections: 9457 µs

These are one-machine measurements for the six-region fixture, not projections
for a full Earth dataset.

One local economic diagnostic run measured:

- 100 industries: 3899 µs per 3600-second production tick
- 500 industries: 22136 µs per 3600-second production tick
- 1000 industries: 36302 µs per 3600-second production tick

The static-memory monitor reported no measurable delta in this environment.
These are synthetic fixture measurements, not full-world performance claims.

## Known problems

- Save migration is intentionally limited to explicit format-1 compatibility.
  A general migration framework is not implemented.
- Save recovery is basic: the system uses a temporary file and atomic rename,
  but it does not keep a backup of an earlier valid save.
- Extremely low frame rates may leave strategic simulation time behind because
  the clock caps processed fixed steps per rendering frame.
- The initial UI is functional and intentionally minimal.
- Corrupted-save tests intentionally produce Godot error logs while verifying
  that the system rejects the data safely.
- Local validation is not automated by CI.
- [F-22A aircraft](scenes/units/aircraft/f22a.tscn) is selectable in isolation, not spawned in the main scene.
- Save overwrite behavior has only been validated on Linux; Windows behavior
  remains unverified.
- The UI settings panel contains no active setting until one has behavior.
- The strategic map is schematic and has only been validated headlessly.
- Country and territory values are provisional placeholders, not verified
  real-world statistics.
- The geographic map is a low-resolution 2D schematic and has only been
  headlessly validated.
- Natural Earth country boundaries are de facto boundaries and may not match
  every user's political view.
- Natural Earth Admin-1 is beta and may not reflect current administrative
  changes in every country.
- Regional terrain and population values are unknown; no statistics were
  fabricated.
- The regional dataset contains only six selected subdivisions and does not
  provide complete Earth coverage.
- The subdivision map has only been headlessly validated.
- The economic interface has only been headlessly validated.
- The economy is a national aggregate model; regional inventories,
  transportation, trade, and private investment are not implemented.
- Government debt, inflation, exchange rates, and advanced banking are future
  integration points.
- Government finance records unmet mandatory and discretionary obligations;
  discretionary spending is rejected when unavailable funds are insufficient.

## Recommended next task

Implement the next focused military-production integration:

1. Define military equipment recipes from existing economic goods.
2. Add a minimal military-production command.
3. Consume military components through explicit military interfaces.
4. Preserve economy and save format compatibility.

Do not add the full economy, military simulation, tactical combat, or
multiplayer.
