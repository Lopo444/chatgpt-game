# Development Status

## Current state

The repository contains a minimum viable core framework.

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

Not implemented:

- Detailed world simulation.
- Economy gameplay.
- Military simulation gameplay.
- Tactical combat.
- Multiplayer.
- Data schemas and loaders.
- Asset registry.
- Save migration and production-grade backup/recovery.
- Automated CI and release automation.
- Git LFS configuration.
- A second save format or migration implementation.

## Validation baseline

The project must open with Godot 4.4.1 and the main scene must start in
headless mode.

The project is validated with the official Godot 4.4.1 stable binary.

Validation performed:

- Editor/project initialization: passed.
- Main scene headless start: passed.
- Core framework test script: passed.
- Git whitespace check: passed.

The test script is run with:

```bash
godot --headless --path . --script res://tests/core_framework_test.gd
```

## Known problems

- Save migration is not implemented; save format version 1 is the only
  supported format.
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

## Recommended next task

Implement the smallest world-simulation vertical slice:

1. Define a data-driven country and territory definition.
2. Add explicit territory ownership/control commands.
3. Publish a typed territorial-change event.
4. Keep the authoritative state in `GameState`.
5. Add focused tests and a simple map placeholder.

Do not add the full economy, military simulation, tactical combat, or
multiplayer.
