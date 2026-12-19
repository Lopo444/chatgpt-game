# Walk-in tactical capsule and FPS/RTS handoff diagnostic

Run in a fresh Godot 4.4.1 checkout after importing the project. Use a separate APPDATA and FIELD_PORTABLE=1:

    godot --headless --path . --script res://tests/walkin_handoff_diagnostic.gd
    godot --headless --path . --script res://tests/walkin_handoff_diagnostic.gd -- --walkin-handoff-diagnostic
    godot --headless --path . --script res://tests/walkin_handoff_diagnostic.gd -- --walkin-handoff-diagnostic --walkin-handoff-campaign
    godot --headless --path . --script res://tests/walkin_handoff_diagnostic.gd -- --walkin-handoff-diagnostic --walkin-handoff-roundtrip

No flag creates no field or capsule. With the flag, the runner defaults to a disposable ordinary Quick field (seed 442217), suppresses its simulation loop, and uses an accepted cottage's exact pose and yard survey. The optional Campaign case separately enters the normal California campaign field, pinning seed 1735689600, GeneratedBuilding_70, measured size/yaw, and 99 surveyed terrain points before running the same traversal. It redirects the campaign harness to a dedicated diagnostic save prefix in isolated APPDATA. It checks that the generated WorldEnvironment, sky and sun remain present; headless mode does not establish rendered image quality. The one original solid collider is suspended only in this test instance after the segmented, graded replica validates. Only the test actor ignores the underlying native terrain collider; its ground contact comes from the surveyed replica.

The runner uses the real existing tactical infantry, capsule, selection, and FPS/RTS CommandMode handoff; the first-person display is a neutral stub. It drives the capsule directly with a bounded grounded physics loop, not the ordinary terrain-snapping floating-body tactical tick. It checks real eye continuity each moving tick, crossing the threshold in both directions, stationary floor support, stable actor transform and selection across indoor release/reacquisition, blocked facade/aperture, and collision/support validation for a previously recorded yard recovery point. A blocked recovery point fails closed: the runner releases input without teleporting the actor and disposes of the test field.

The separately selected Quick roundtrip writes and reloads only a small isolated diagnostic record (map seed, lot ID, fixture profile version, and local feet position). It rechecks identity, actual capsule clearance, and floor support; wrong lot/version or a record inside a physical wall uses the validated yard anchor. This is neither a production save nor a test of production snapshot integration.

This is not a live-game option. It enables no new ordinary control, navigation, AI, saves, or production floor policy. Do not enable regular-battle interiors on the strength of this test alone: the live terrain/collision merger and sampled-floor policy, production campaign integration, live saved profile identity and restoration, inaccessible-exit handling, and rendered eye/RTS lighting remain separate gates.
