# Current State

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
