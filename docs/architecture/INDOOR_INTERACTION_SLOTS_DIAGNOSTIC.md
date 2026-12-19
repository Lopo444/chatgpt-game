# Indoor interaction slots: detached cottage diagnostic

This is an opt-in data/selection diagnostic, not a live infantry order or combat system. It neither touches production garrisons nor moves an actor along the whole route. Run on a portable local project with isolated user data:

    godot --headless --path . --script res://tests/indoor_interaction_slots_test.gd -- --cottage-walkin-fixture --indoor-slot-diagnostic

Without the second flag no world or slots are created. The diagnostic reuses the accepted Quick/campaign cottage profile and its actual room/furniture dimensions. Its explicit aperture contract exercises window selection only in a detached test profile. Legacy garrison openings can be inferred even through a solid wall, so those do not create window slots. Wall candidates are present on accepted real building footprints, but those original live buildings remain unchanged and solid.

- **Local geometry:** Own footing height is supplied by the caller. Stable IDs combine accepted site, schema version and edge/side or authored aperture ID. Wall geometry and axes are in the local room frame; a rigid transform converts points and facing to world coordinates.
- **Clearance:** Final approach and hold must remain inside the wall clearance and outside capsule-inflated furniture. Holding does not block the center aisle. The setup pose shares the validated hold position. The aperture view target is a visual marker and never a walking waypoint. This is not a full approach path or a moving-actor overlap query.
- **Availability:** The original building must be usable; window aperture IDs also need an explicit true state. Absent, closed or blocked windows are not selectable; destroyed sites release all bookings. Reservation checks both IDs and overlapping hold volumes, is owner-scoped, and supports release and one-slot transfers. The caller owns the lifecycle and should apply state changes before ranking/reserving. Reservations are not written to saves.
- **Before live use:** Require art- and collision-aligned real aperture metadata, use the working walking route from the existing navigation/garrison bridge, validate the whole walkable approach and dynamically occupied space, then test gameplay save and reload. Preserve the legacy garrison fallback. No whole-room navigation, weapon behavior or tactical right-click action is enabled here.
