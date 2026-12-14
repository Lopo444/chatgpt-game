# Development Status

## Current state

The repository contains a core framework and a first world-simulation
foundation.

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

Not implemented:

- Detailed world simulation.
- Economy gameplay.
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
- Git whitespace check: passed.

The test script is run with:

```bash
godot --headless --path . --script res://tests/core_framework_test.gd
godot --headless --path . --script res://tests/world_simulation_test.gd
```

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
- Asset workflow is documented but no authored assets are present yet.
- Save overwrite behavior has only been validated on Linux; Windows behavior
  remains unverified.
- The UI settings panel contains no active setting until one has behavior.
- The strategic map is schematic and has only been validated headlessly.
- Country and territory values are provisional placeholders, not verified
  real-world statistics.

## Recommended next task

Implement the next focused world-map slice:

1. Define a replaceable Earth-region data schema.
2. Add a small real-world region set with verified source metadata.
3. Integrate border rendering without changing world commands.
4. Add map-camera and selection tests.
5. Preserve save format compatibility.

Do not add the full economy, military simulation, tactical combat, or
multiplayer.
