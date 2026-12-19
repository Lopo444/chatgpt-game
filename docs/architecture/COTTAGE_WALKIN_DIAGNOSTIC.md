# Cottage walk-in physics diagnostic

This verifies a real door aperture, **not** live walk-in interiors in Meridian. The diagnostic samples one genuinely accepted existing modular cottage in a Quick field and one in a campaign field. It reads each solid body's actual collider dimensions, yaw, centered garrison socket and nearby terrain variation. After the field is freed, it builds one detached collision replica at the diagnostic origin and drives a Godot capsule matching the infantry dimensions across a segmented facade. It does not reuse the facade art as a collider.

- The detached fixture retains 99 exact doorway-yard survey heights from the actual field and uses them as a local triangulated collider. Only the inserted threshold row and the level interior floor are modeled; no height samples are flattened. Eligibility still enforces a 16 cm coarse site span and a separate approach slope limit. Banked terrain and integration with the live field body remain unproven.
- The gravity-driven capsule must settle on the surveyed yard, cross the threshold and settle on the interior floor, then exit to the yard. Each actual physics-tick displacement is bounded below 9 cm. The capsule must cross the doorway plane once entering and once exiting, with no vertical bypass. The wall adjacent to the door must block, and putting a test-only blocker in the actual opening must prevent centerline traversal.
- Only a supported profile with a valid compact footprint, explicitly centered doorway and acceptable terrain samples can build a shell. Version 1 layout choice is derived from map seed and accepted lot identity; it is not serialized. The missing-survey and detached-fixture checks prove that invalid geometry attaches no partial collider. No private assets or import changes.
- This fixture is a separately invoked test script, disabled without the explicit flag. No live structure/body/terrain, macro navigation, garrison, save schema or possession behavior is modified. No standard save files are read or written by the test, which points the campaign fixture at a distinct user-data save path anyway.

With a separate APPDATA directory and FIELD_PORTABLE=1:

    godot --headless --path . --script res://tests/cottage_walkin_fixture_test.gd
    godot --headless --path . --script res://tests/cottage_walkin_fixture_test.gd -- --cottage-walkin-fixture

## Gates before live integration

Keep the physical doorway profile explicitly versioned in the field save, with old and unsupported layouts remaining solid. A deterministic collision-checked exterior anchor is required for failed restore or exiting direct control; never trap a player in possession. Confirm indoor floor sampling overrides terrain snap at the threshold, level native movement with actual tactical infantry, and no movement skip in or near the doorway. Keep garrison seating separate from physical occupancy and preserve original route/obstacle IDs. Validate live destruction, reissued movement, and first-person→RTS→first-person handoff and new/old reload paths before enabling the runtime feature. Do not add stairs, vehicle access, or an indoor RTS route until these checks pass.
