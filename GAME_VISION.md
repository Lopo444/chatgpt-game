# Game Vision

## Confirmed design requirements

- Modern Earth setting, approximately 2025-2026.
- Open-ended sandbox without mandatory victory conditions.
- Player-controlled countries with economy, government, military, diplomacy,
  and tactical operations.
- Strategic Earth map, political borders, formations, and dynamic territorial
  control.
- Moderately detailed economy with production chains, markets, businesses,
  employment, trade, and government finances.
- Government laws, policies, and diplomacy.
- Military formations, equipment inventories, manpower, and logistics.
- Procedurally generated tactical battlefields with individual infantry and
  vehicle combat.
- Reinforcement waves, tactical reserves, and automatic battle resolution.
- Player-hosted, host-authoritative multiplayer for approximately 2-10
  players.
- AI-controlled countries.
- Reliable saving and loading.
- Performance-conscious simulation and rendering.

## Initial prototype scope

The current repository contains a core framework and first world foundation:

- A valid Godot 4.4 project.
- A functional initial menu and placeholder strategic screen.
- A centralized authoritative game state.
- A fixed-step strategic simulation clock.
- A central game manager and versioned save/load framework.
- Data-driven country and territory definitions.
- A schematic interactive strategic map.
- Focused core and world tests.
- Directory boundaries for future systems.
- Architecture and development documentation.

The prototype does not implement the full economy, detailed Earth map,
multiplayer, or tactical combat.

## Future expansion

The systems listed in the confirmed requirements are long-term goals. They
should be implemented incrementally, with measurable vertical slices rather
than all-at-once framework work.

The first playable slice should be selected only after the core state,
simulation clock, save format, and module interfaces are established.

## Technical assumptions

- Godot 4.4.x is the supported baseline; stable 4.x releases are preferred.
- GDScript is the initial implementation language.
- Blender is the asset-authoring tool.
- GitHub Codespaces is a supported development environment.
- The host owns the authoritative simulation in multiplayer.
- Systems communicate through documented interfaces, not direct mutation of
  unrelated internal state.
- Rendering and simulation remain separate.

## Unresolved architectural decisions

The following decisions are intentionally deferred:

- Exact world-map representation and projection.
- Economic update cadence and market resolution.
- Tactical battlefield scale and unit representation.
- Save format and migration strategy.
- Multiplayer transport and synchronization protocol.
- AI scheduling and decision architecture.
- Asset naming, import, and runtime streaming policy.

These decisions must be documented before their corresponding systems are
implemented.
