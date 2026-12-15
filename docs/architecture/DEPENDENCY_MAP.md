# Dependency Map

`Strategic state -> TacticalBattleRequest -> Tactical battle -> TacticalBattleResult -> Strategic state`

`rts_demo -> tactical_unit, tactical_navigation, procedural_battlefield, objectives`

`tactical_unit -> battle terrain query methods, combat rules`

`procedural_battlefield -> strategic region metadata, terrain services, generation report`

Rules: dependencies flow inward through contracts; controllers may depend on data, but data must not depend on scenes. Diagnostic services may observe systems but must not mutate authoritative state.
