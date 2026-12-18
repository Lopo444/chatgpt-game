# Known Issues

Phase 2L.1A has multiple player support waves per field, three simulated economies, fixed air staging areas and a simplified bilateral policy. Concurrent graphical tests report OpenGL texture leaks at shutdown. See docs/architecture/STRATEGIC_OPERATIONS.md for evidence and limitations.

Phase 2K keeps full physics worlds for hidden engagements. Crowded routes can still trigger repeated path recovery. The 500-actor benchmark is experimental. See docs/architecture/TACTICAL_SCALE.md.

Phase 2I uses assisted target selection and approximate stance silhouettes. Actors still represent grouped campaign inventory. Hidden fields retain physics and memory. See docs/architecture/FIELD_CONTROL.md.

- Validate terrain/road/unit vertical alignment across slopes.
- Water avoidance is not fully integrated with A* bridge routing.
- Objective and target scans are O(units x objectives/units) and need spatial indexing for 100+ units.
- Forest navigation uses approximate blockers rather than per-tree collision.
- Runtime class and source path renames require full headless validation.
- Procedural terrain normals and chunk streaming need production implementation.

- External visual scenes are pending. Verify imported scale and socket transforms in a rendered session. Optional generator overrides are reported separately.
- Reinforcement positions use the team spawn and elevation but still need occupancy-aware placement.

- Earth has three campaign countries and six mutable Admin-1 control records. Other areas can have occupation records and may permit allied transit. The tile cache is synchronous. Small islands and border pixels are approximate. No DEM or logistics graph yet. Routes use a coarse land grid with inferred crossings and sparse peak barriers. Long searches can hit a window limit. Delivery checks home geography and road status only. It does not trace routes to depots.

- Each delegated field still runs physics. The roster starts with two groups and can expand through Forces. Support is available to the initiating side within the field actor cap. Intercept uses an opposing reserve when no deployed opponent is in contact. Personnel loss scaling and ticket rates are provisional. Occupied units use opening markers or generated edge positions. No interior routing or per-opening field of view. Campaign saves restore field state but do not guarantee identical physics replay.
