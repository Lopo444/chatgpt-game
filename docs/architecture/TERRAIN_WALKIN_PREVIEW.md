# One-site native-terrain walk-in preview

This is a reversible diagnostic, not a normal game mode. Run Godot 4.4.1 from the project root after importing, with a disposable APPDATA and FIELD_PORTABLE=1. The Campaign case inherits a dedicated diagnostic save prefix; neither case uses live saves.

    godot --headless --script res://tests/terrain_walkin_preview_test.gd
    godot --headless --script res://tests/terrain_walkin_preview_test.gd -- --terrain-walkin-preview
    godot --headless --script res://tests/terrain_walkin_preview_test.gd -- --terrain-walkin-preview --walkin-handoff-campaign

No flag builds no field or preview. The opt-in loads the actual seeded Quick/Campaign field and uses one surveyed modular cottage at its exact generated position and yaw. The test only suspends that original building's collider after preparing and validating its replacement geometry. Failure to read authentic native collision beneath the apron, or a mismatched/invalid profile, leaves the built original as-is. The detached shape is disposed and the original solid restored at the end.

The preview never removes, cuts, edits, or excludes the native terrain collider. It adds an elevated interior slab and a roughly 2.5×3.25 m approach above the native terrain, the outer sampled vertices of which match native collision. The same scoped production infantry capsule moves from native terrain to apron/floor and back. The test verifies actual floor contacts from Godot rather than merely comparing sampled heights, bounds physical position change at the seam, and checks stable actor and camera handoff. The preview_step method accepts clamped camera-relative walking axes only with the test actor possessed and a prepared shell. It uses grounded CharacterBody3D motion and ordinary CommandMode camera control in the disposable field; no gameplay key mapping, AI, combat logic, save schema, global character motion mode, or tactical movement loop is changed.

Unverified: arbitrary terrain grades and wider room profiles; multi-site or player free roam; invalidation while occupied in live play; third-party topology/catalog changes; visual apron/plaster or lighting quality; ordinary tactical movement still uses its own floating terrain-snap policy. A pass here does not make the cottage walkable in regular battles.
