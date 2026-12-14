# Game Systems

This document defines system responsibilities and interfaces. It is not a
implementation checklist.

## Core simulation

**Purpose:** Own authoritative state, simulation time, command validation, and
subsystem lifecycle.

**Interfaces:** Start, pause, tick, apply command, query state, save, and load.

**Current status:** Core foundation implemented: authoritative `GameState`,
simulation clock, lifecycle coordination, and versioned save/load. Command
queue and subsystem registration remain future work.

## World simulation

**Purpose:** Represent Earth, political borders, strategic locations, and
territorial control.

**Interfaces:** Territory queries, ownership changes, location lookup, and
world-event publication.

The `territorial_change` event contains `territory_id`, `previous_value`,
`new_value`, and `change_type`. `change_type` is `political_owner` or
`military_controller`.

**Current status:** Foundation implemented with data-driven country and
territory definitions, explicit owner/controller commands, queries, typed
territorial-change events, country selection, a schematic regional map,
low-resolution Natural Earth country geometry, and verified Natural Earth
Admin-1 subdivisions for California, Nevada, North Yorkshire, East Riding of
Yorkshire, Paris, and Hauts-de-Seine. Detailed Earth region coverage and a 3D
globe remain future work.

## Economic simulation

**Purpose:** Model production chains, markets, businesses, employment, trade,
and government finances.

**Interfaces:** Economic commands, market queries, and economic-event
publication.

**Current status:** Foundation implemented with data-driven goods and
industry types, deterministic hourly production, daily market and government
updates, workforce allocation, construction commands, economic UI queries,
and save-format-3 integration. International trade and private investment
remain future work.

## Military simulation

**Purpose:** Model formations, equipment inventories, manpower, logistics,
and strategic orders.

**Interfaces:** Formation commands and queries, equipment changes, logistics
queries, and military-event publication.

**Current status:** Not implemented.

## Tactical combat

**Purpose:** Generate tactical battlefields and simulate individual infantry,
vehicle, reinforcement, reserve, and automatic-resolution behavior.

**Interfaces:** Battlefield creation, tactical commands, unit queries, and
tactical-event publication.

**Current status:** Not implemented.

## Multiplayer networking

**Purpose:** Submit and validate player commands, synchronize host-authoritative
state, and manage player sessions.

**Interfaces:** Host/client lifecycle, command submission, validation result,
and state synchronization.

**Current status:** Not implemented.

## User interface

**Purpose:** Present state and collect player input.

**Interfaces:** Read-only state queries and user commands.

**Current status:** Functional initial main menu, settings panel, save/load
slot selection, strategic screen, and economic management screen. The
interface queries the game manager and does not own authoritative state.

## Data and configuration

**Purpose:** Load and validate data-driven definitions for economic, military,
and other systems.

**Interfaces:** Typed definition lookup and validation reports.

**Current status:** World JSON definitions are loaded and validated by
`WorldData`; economic goods, industry types, and starting economies are loaded
and validated by `EconomyData`. A general-purpose schema and loader framework
remains future work.

## Asset management

**Purpose:** Register and access runtime assets without coupling simulation
logic to asset paths.

**Interfaces:** Typed asset lookup and optional preload/unload operations.

**Current status:** Directory structure only.

## Cross-system rules

- Simulation modules own their state.
- UI and rendering never mutate authoritative state directly.
- Commands are validated before they change state.
- Events describe completed changes, not speculative UI actions.
- Data definitions are immutable at runtime unless explicitly hot-reloaded.
