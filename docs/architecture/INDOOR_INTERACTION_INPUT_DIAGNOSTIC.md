# Indoor right-click bridge: detached diagnostic

This opt-in Godot sandbox only connects input/selection to the existing indoor slot registry. It does not attach to the live battles or activate movement. Run with separate user data:

    godot --headless --path . --script res://tests/indoor_interaction_adapter_test.gd -- --indoor-input-diagnostic

Without the flag, the test starts no camera, pawn or marker. With it, two neutral actor nodes and one camera live in a detached rotated fixture. The test uses actual camera projection and collision-space queries, not a fabricated screen outcome.

- Configure with explicit opt-in, track pawns by stable subject ID, and set current site and aperture state with apply_site_state. Missing or stale legacy window data cannot be treated as passable geometry.
- A pressed, explicitly supplied right mouse event in the active viewport becomes a Camera3D ray. Pick only nearby validated projected targets before real collision, in the caller's collision mask. The adapter consumes no global input and is not a production right-click handler. Run this from a physics-safe tick. Agents call request(subject, slot_id); the path validates the same registry/state and uses the same preview, without pretending an agent has camera line-of-sight. The caller must keep actual aperture state synchronized.
- Preview (blue) is non-exclusive. Explicit commit(subject, token) requests ownership from the same registry (green), rejecting overlapping reservations and clearing conflicting previews. Retries are idempotent; a new selection cannot release a committed subject. Subject+token guard delayed commit and cancellation. Remove a tracked subject or invalidate its opening/site and the pending or committed marker disappears. Marker geometry is unshaded, local and collision-free.
- **Gate before live use:** ordinary game interactions remain untouched. The diagnostic has no traversing pawn; possession/round-trip, safe fallback, actual doorway and whole-room navigation, point-in-clearance at live arrival and persistence all precede a real commit. The caller must require actual arrival rather than using diagnostic acceptance or an arbitrary callback. No peek animation, garrison change, save changes or firing behavior is enabled.
