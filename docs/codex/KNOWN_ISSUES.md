# Known Issues

- Validate terrain/road/unit vertical alignment across slopes.
- Water avoidance is not fully integrated with A* bridge routing.
- Objective and target scans are O(units × objectives/units) and need spatial indexing for 100+ units.
- Forest navigation uses approximate blockers rather than per-tree collision.
- Runtime class and source path renames require full headless validation.
- Procedural terrain normals and chunk streaming need production implementation.
