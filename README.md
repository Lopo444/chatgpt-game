# ChatGPT Game

A modern geopolitical, economic, grand-strategy, and real-time tactical warfare
simulator built with Godot 4.x and GDScript.

This repository contains a core framework and first world-simulation
foundation. It does not yet implement the full economy, detailed Earth map,
multiplayer, or tactical combat.

## Requirements

- Godot Engine 4.4.1 stable (recommended)
- Git
- A desktop environment capable of running Godot

Godot 4.4.x is the supported baseline for this repository. Use a stable 4.4.x
release rather than a development build. A later Godot 4.x release may be used
after the project is tested with it.

## Run locally

1. Clone the repository and open a terminal in its root.
2. Open `project.godot` in Godot 4.4.1.
3. Press **F6** or use **Run Current Scene** to start the initial scene.

The project main scene is `scenes/main.tscn`.

To run from the command line:

```bash
godot --path . --editor --quit
godot --headless --path . --quit
godot --headless --path . --script res://tests/core_framework_test.gd
godot --headless --path . --script res://tests/world_simulation_test.gd
```

The first command validates that the project opens in the editor. The second
starts the main scene in headless mode. The final two commands run focused
core and world tests.

## Project structure

```text
assets/          Blender sources, exported models, textures, materials,
                 animations, and audio
data/            Data-driven definitions and schema documentation
scenes/          Reusable scenes and the initial main scene
src/
  core/          Authoritative state, simulation clock, and shared interfaces
  world/         Earth/world state and territorial control
  economy/       Economy simulation
  military/      Military simulation
  tactical/      Tactical combat
  multiplayer/   Host-authoritative networking
  ui/            UI controllers and presentation-only logic
  data/          Data loading and validation
  assets/        Asset registry and runtime asset access
scripts/         Project-level GDScript helpers
```

Module folders are intentionally present before their systems are implemented.
Do not add cross-module dependencies without documenting the interface.

## Documentation

- [GAME_VISION.md](GAME_VISION.md): product vision and scope boundaries
- [ARCHITECTURE.md](ARCHITECTURE.md): authoritative state and module architecture
- [GAME_SYSTEMS.md](GAME_SYSTEMS.md): system responsibilities and interfaces
- [DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md): current implementation status
- [AI_INSTRUCTIONS.md](AI_INSTRUCTIONS.md): repository workflow for AI agents
- [CONTRIBUTING.md](CONTRIBUTING.md): team workflow, Git, review, and QA
- [ASSET_WORKFLOW.md](ASSET_WORKFLOW.md): Blender-to-Godot asset workflow
- [AGENTS.md](AGENTS.md): short pointer for agent tooling
- [.github/copilot-instructions.md](.github/copilot-instructions.md): concise
  repository-specific coding rules

## Contribution workflow

- Keep changes small and focused.
- Preserve the authoritative state and module boundaries.
- Use GDScript and data-driven definitions.
- Add or update documentation when behavior or architecture changes.
- Run the project validation commands before submitting changes.

See [AI_INSTRUCTIONS.md](AI_INSTRUCTIONS.md) for agent rules,
[CONTRIBUTING.md](CONTRIBUTING.md) for team workflow, and
[ASSET_WORKFLOW.md](ASSET_WORKFLOW.md) for asset integration.
