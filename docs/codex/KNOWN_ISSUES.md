# Known Issues

- Validate terrain/road/unit vertical alignment across slopes.
- Water avoidance is not fully integrated with A* bridge routing.
- Objective and target scans are O(units x objectives/units) and need spatial indexing for 100+ units.
- Forest navigation uses approximate blockers rather than per-tree collision.
- Runtime class and source path renames require full headless validation.
- Procedural terrain normals and chunk streaming need production implementation.

- External visual scenes are pending. Verify imported scale and socket transforms in a rendered session. Optional generator overrides are reported separately.
- Reinforcement positions use the team spawn and elevation but still need occupancy-aware placement.

- Earth has three campaign countries and six mutable Admin-1 control records. Other features are inspection-only. The tile cache is synchronous. Small islands and border pixels are approximate. No DEM or logistics graph yet. Routes use a coarse land grid with inferred crossings and sparse peak barriers. Long searches can hit a window limit. Logistics are local recovery, without depot connectivity.

- One live encounter at a time. Intercept uses an opposing reserve when no deployed opponent is in contact. Personnel loss scaling and the 180-second limit are provisional. Campaign saves restore field state but do not guarantee identical physics replay.
