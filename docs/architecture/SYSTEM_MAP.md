# System Map

| System | Canonical path | Responsibility | Must not own |
|---|---|---|---|
| Strategic globe | `src/world/earth_globe.gd` | Geographic selection and presentation | Tactical combat authority |
| Tactical battle | `src/tactical/rts_demo.gd` | Battle orchestration and orders | Unit art assets |
| Tactical unit | `src/tactical/tactical_unit.gd` | Unit runtime behavior | Strategic economy |
| Navigation | `src/tactical/tactical_navigation.gd` | Routes, reservations, clearances | Combat damage |
| Generator | `src/tactical/generation/` | Deterministic map construction | Persistent strategic state |
| Contracts | `src/contracts/` | Stable request/result DTOs | Rendering |
| Save | `src/save/` | Versioned persistence and migrations | Gameplay decisions |
| Diagnostics | `src/diagnostics/` | Counters and reports | Balance authority |
