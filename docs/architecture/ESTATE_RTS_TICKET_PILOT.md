# Estate RTS ticket pilot

This diagnostic adds an opt-in, one-actor movement ticket for the exact
furnished estate review. No normal RTS input handler is installed. An open
front door, a real certified room and its colliders, a free approach, a
checked recovery point, and one selected unpossessed infantry are required.
The interior route is capsule-swept and its ownership is rechecked before
temporary grounding. A single doorway lease serializes crossing only; it
does not define how many characters a building can accommodate. Nothing
changes the existing cover, hit, garrison, or saved-battle rules.

The isolated fixture physically walks one character both ways. A waiting
ticket can be dropped without changing its actor. Following commitment,
the ticket cannot be cleared until the actor walks fully outside, and the
existing collision mask and motion mode are restored after exit. Temporary
first-person interaction opens the already implemented estate doors in the
fixture; there is no live RTS door-opening or move order yet.

Examples (portable estate review only):
```
godot --headless --path . --script res://tests/structure_capsule_binding_test.gd
godot --headless --path . --script res://tests/structure_portal_lease_test.gd
godot --headless --path . --script res://tests/estate_rts_capsule_walk_test.gd -- --estate-review-fixture --live-estate-entry --estate-generated-furnishings --estate-furnished-glazing --estate-save-guard-test --estate-rts-entry-staging
```

Existing control and field behaviors remain in place with the flag absent.
A future real player order must own field tick, cancellation, forced
retirement / invalidation, and save deferral for an active crossing before
this can be exposed beyond the diagnostic.
