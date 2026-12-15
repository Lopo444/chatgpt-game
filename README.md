# ChatGPT Game

A modern geopolitical, economic, grand-strategy, and real-time tactical warfare
simulator built with Godot 4.x and GDScript.

This repository contains a core framework, geographic world-simulation
foundation, and economic simulation foundation. It does not yet implement
advanced economy gameplay, detailed Earth map, multiplayer, or tactical
combat.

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
godot --headless --path . --script res://tests/geographic_foundation_test.gd
godot --headless --path . --script res://tests/regional_geography_test.gd
godot --headless --path . --script res://tests/economic_simulation_test.gd
```

The first command validates that the project opens in the editor. The second
starts the main scene in headless mode. The final five commands run focused
core, world, geographic, regional, and economic tests.

## Geographic data

The initial country geometry uses Natural Earth 1:110m Admin 0 Countries,
version 5.1.1. The data is public domain:

- Dataset:
  https://www.naturalearthdata.com/downloads/110m-cultural-vectors/110m-admin-0-countries/
- Terms:
  https://www.naturalearthdata.com/about/terms-of-use/

The repository contains only the USA, GBR, and FRA features extracted from
the source GeoJSON without additional simplification. Coordinates use WGS84
longitude/latitude in `[longitude, latitude]` order.

The initial regional dataset uses Natural Earth 1:10m Admin 1 States
Provinces, version 5.1.1. It contains six verified adjacent subdivisions:
California/Nevada, North Yorkshire/East Riding of Yorkshire, and Paris/
Hauts-de-Seine. The source is public domain:

- Dataset:
  https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-admin-1-states-provinces/
- Terms:
  https://www.naturalearthdata.com/about/terms-of-use/

No additional simplification was performed. Terrain and population fields are
marked unknown where the source does not provide verified values.

## Economic data

Economic definitions are stored in:

- `data/economic_goods.json`
- `data/industry_types.json`
- `data/economic_starting_conditions.json`

The 12 provisional goods and 12 industry types are synthetic gameplay data,
not verified real-world prices or statistics. Quantities and money use fixed
point integers at a scale of 1000.

The economy performs hourly production, daily market adjustments, and daily
government finance updates using the existing strategic simulation clock.
Production inputs are consumed before outputs are created. Scarce inputs are
allocated proportionally across industries to avoid processing-order
advantages.

Save format 3 stores the complete economic state. Formats 1 and 2 remain
loadable; legacy basic economic records are migrated when static definitions
are available.

### Manual regional-map inspection

In Godot 4.4:

1. Run `scenes/main.tscn`.
2. Start a new game.
3. Select **Subdivision View**.
4. Verify California/Nevada, North Yorkshire/East Riding of Yorkshire, and
   Paris/Hauts-de-Seine boundaries.
5. Use the mouse wheel to zoom and left-drag to pan.
6. Select a region and verify its owner/controller information.

### Manual economic-interface inspection

In Godot 4.4:

1. Run `scenes/main.tscn`.
2. Start a new game.
3. Select **Economy** from the strategic screen.
4. Verify treasury, inventory, market, production, shortages, industries,
   and employment.
5. Construct an industry and verify the treasury/material deduction.
6. Return to the strategic map.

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

## F-22A aircraft

Open [the unit scene](scenes/units/aircraft/f22a.tscn) in Godot 4.4.1.
In the 3D viewport, select **Visual → f22a → fuselage** and press **F**.
The unit has no camera of its own and is not spawned in the main scene.

[Runtime GLB](assets/models/aircraft/f22a_game.glb) · [Editable Blender copy](assets/source/blender/aircraft/f22a_game.blend) · [Preparation notes](reports/f22a_pipeline.md)

With Blender 5.3.1 and Godot 4.4.1 on PATH, run
`bash scripts/blender/validate_f22a.sh` from the repository root.
Set `BLENDER_BIN` and `GODOT_BIN` to executable paths if needed.
This checks the existing GLB, project startup, scene, collision, selection,
textures and LODs without regenerating the model.
