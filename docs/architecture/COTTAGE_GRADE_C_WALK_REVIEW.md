# Grade C cottage walking review, phase 1

This is the first runnable, headless component of a future user-controlled cottage review. It does not register a scene, menu entry, live battle feature, or save format. It has no graphical window or physical input integration.

Use the same imported Godot 4.4.1 project, isolated APPDATA and FIELD_PORTABLE=1 as the native terrain diagnostic:

    godot --headless --script res://tests/cottage_grade_c_walk_review.gd
    godot --headless --script res://tests/cottage_grade_c_walk_review.gd -- --cottage-review-walk-v1
    godot --headless --script res://tests/cottage_grade_c_walk_review.gd -- --cottage-review-walk-v1 --interactive

With no flag, no world or actor is created. The explicit review launches only the disposable California Campaign benchmark, GeneratedBuilding_70 at seed 1735689600, retains its production environment and existing active terrain collider, and verifies entry/exit with the ordinary infantry capsule, using the grounded review movement loop and exact CommandMode FPS/RTS camera handoff. Unexpected profile/terrain support leaves the original stock body untouched. The last example is deliberately refused, as is a non-headless process after entry into the script.

The pinned Grade C file is the same approved original visual-only GLB and CC0 atlas documented in KITCHEN_PROVING_GROUND.md. It is loaded by verified digest directly from the repository, not from a download or a user-private asset. Its one 2,968-triangle mesh remains collision-free. The review hides collision-placeholder artwork and applies a bounded visual-only local vertical fit of approximately 1.27 cm (reject larger than 2 cm) to place the existing art datum on the independently measured room slab. It changes no source vertices, textures, collision, or rights. It verifies the asset and room are present together; it does not render or evaluate pixels.

A walking-only W/A/S/D gate independently checks disabled/unfocused/RTS rejection, normalized diagonals, focus loss and handoff clearing held keys, and no stale autorepeat restarting movement. Actual headless motion uses that gate with synthetic axes; ordinary game input is not bound. There are no firing actions, squad commands, or AI.

Before adding a user-launched native review, use a purpose-built standalone entry. Explicitly authorize its monitor/window placement before creation and require the user to focus that review voluntarily; never steal focus or simulate input on a shared desktop. Route only review-owned key events plus genuine window focus signals to the guard. Release possession and clear physical velocity on blur, close, or preview invalidation; visually review the fitted floor, threshold, and doorway from the natural eye and RTS cameras. Furniture remains visual-only; room navigation, production physics/save integration, damage, and arbitrary floorplans are outside this fixture.
