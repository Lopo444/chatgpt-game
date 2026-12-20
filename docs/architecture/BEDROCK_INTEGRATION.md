# Bedrock: terrain construction and campaign focus

Bedrock builds the same generated terrain from fewer CPU-side allocations.
During the initial build, a tile reuses index and neutral-color arrays keyed
by its width **and** height. Height, normals, mesh ownership, collision
ownership, and shadow choices remain tile-local. Impact rebuilds use the
existing subdivided-cell path, not the templates. Removed the unused
whole-field UV and index buffers. No terrain samples or graphics settings
changed.

Campaign focus is view-only. Returning to the map and reopening an existing
fight does not implicitly resume a paused clock. Activating the currently
visible fight again does not briefly hide it and clear direct control.
Space remains the explicit resume action.

## Validation

Five alternating stock and candidate processes per side on the primary
Windows PC, Godot 4.4.1, Compatibility, headless, Balanced and rain, with
identical public asset inputs. Each process creates the same four ordinary
generated battles. The timed full field is root add through return;
fingerprinting comes afterward. The mesh stage covers initial mesh and
collision tile construction but not district/height generation.

| Seed and size | Mesh stage before → after (median ms) | Full field before → after (median ms) |
| --- | ---: | ---: |
| 81210 temperate local | 158.7 → 115.0 | 996.6 → 906.2 |
| 81213 forest local | 149.7 → 109.3 | 880.7 → 827.9 |
| 81215 desert sector | 410.3 → 308.2 | 1794.7 → 1702.5 |
| 81212 snow local | 151.3 → 111.4 | 873.1 → 827.9 |

All four exact fingerprints matched on all measured runs, combining
generated vertices, district and road/water data, crop identity, every tile's
mesh arrays, collider triangle order and shadow policy. These were
repeated-process measurements on a shared desktop, not cold disk tests.
No native first-frame, GPU, rendered visual, or FPS claims.

`tests/bedrock_load_benchmark.gd` prints timings and fingerprints. Historical
comparison used the original construction paths with the same timestamps,
selected by a temporary experiment flag, not included in the build.
`tests/bedrock_seam_test.gd` checks that an edit spanning a tile border updates
both affected colliders and leaves a third same-size tile byte-identical.
The campaign playthrough regression covers pause, repeated entry, explicit
resume, and the ordinary save/load loop.
