# Furnished cottage cutaway pilot

Launch the ordinary tactical or campaign scene with `-- --rural-interior-cutaway` to inspect furnished room layouts. In each generated field the pilot reserves at most one of each eligible rural facade (Farm Lane, Orchard End, Market Smallholding). Move within 44 m of a marked pilot lot to see its room. Leaving range restores the intact exterior. Normal play creates no pilot room, changes no glazing, and retains the usual garrison interaction. There is no indoor movement in this experiment.

The cutaway uses the existing body position, rotation and generated dimensions. At least 5.5 × 5.5 m fits a single furnished room with a nominal 0.26 m wall setback. Tables, two tucked chairs, shelves, plank floor, partition and low perimeter walls use simple original geometry and shared paint; the visible aisle is centered, straight, and 1.40 m wide at both door throats. The farm kitchen uses an L-shaped side counter and a compact hearth on a dark stone pad. The workroom seats a narrow bench against a wall with a vise and a crate underneath. The cottage dining room uses a longer dark table and pulls its shelving inward from the back wall. All three use original vertex colors and a single surface. They depend on the tactical terrain seed and quarter-metre lot coordinates, not the battlefield RNG or saved gameplay.

Each rendered room uses one mesh surface with no added collider, signals, lights, or navigation/LOS data. The diagnostic room mesh lives beside, not inside, the gameplay building node so damage code does not mistake it for structure art. The preview ends on a breached or destroyed building and in an inactive viewport. Intact exterior glass still uses opaque reflective shading; this does not implement or imply a walkable opening. Existing two-door garrison stepping, reservation, save data, battlefield visibility and interior occupancy abstractions are unchanged.

## Checks

```
godot --headless --path . --script res://tests/rural_interior_layout_test.gd
godot --headless --path . --script res://tests/rural_interior_layout_test.gd -- --rural-interior-cutaway --interior-export
```

Use disposable application data. The tests check seeded layouts/clearance, room mesh bounds and actual Quick/campaign shell hooks, and assert identical collider masks and dimensions, routes, and damage/save state before and during the cutaway. The optional export writes three color-coded GLB previews to `user://`. It does not run a graphical renderer.

## Next material candidates

Project Augustus's existing, separately staged CC0 sources include [the oak plank material](https://polyhaven.com/a/oak_wood_planks), [rough white plaster](https://polyhaven.com/a/white_plaster_rough_01), [the small bench](https://polyhaven.com/a/painted_wooden_bench), [a chair/table set](https://polyhaven.com/a/outdoor_table_chair_set_01), and [a wooden crate](https://polyhaven.com/a/wooden_crate_02). They are candidates for later reduced furniture kits, not included by the pilot. Outdoor table/chairs are temporary scale references, not proposed historical interior styling.
