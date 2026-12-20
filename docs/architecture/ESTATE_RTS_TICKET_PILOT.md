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

## Paused user walkthrough

The isolated review can expose **Stage estate entry** and **Walk in and
out (paused)**. Start with `--estate-walkthrough --live-estate-entry
--estate-generated-furnishings --estate-furnished-glazing
--estate-rts-entry-staging --estate-review-walk-ticket`. Open the front
doors while controlling a friendly infantry with V and E. Leave the pawn
centered just outside the open doors, return to RTS with V and pause with
Space. Stage the selected pawn, then use the walk button.

The walk is in the paused review only. It uses a single motion writer.
The review locks save/load and other motion controls in the crossing.
A deliberate interruption from a blocked route holds the pawn and allows
a retry rather than releasing collision authority in the doorway.
Do not transfer this to ordinary live battles until all unplanned
retirement and actor-replacement paths have been addressed.

## Geometry-derived room fit

The staged review now reports the number of mutually compatible positions
found from the existing capsule-swept routes. The planner keeps end
positions clear of every other accepted path, so sharing a doorway route
does not mean anyone can stand in another unit's exit. Holding space and
route clearance determine fit, not a building-specific unit cap. The
headless farm-kitchen fixture admitted three positions from four
individually passable routes, and releasing a hold allowed a new
assignment. This remains an estimate for the exact furnished review;
the current native walkthrough still moves one character at a time.

The optional review can mark the certified center of the entry ramp
with a small cyan ring. The marker is projected onto actual floor/ramp
collision in the physics tick and hidden during a walking ticket.
It does not add any collider, move a unit, or make a route eligible.

The batch allocation fixture supplies five stable candidate identities
to the same physically preflighted estate. Three get compatible holds;
two remain unassigned outside. Allocation is independent of selection
order, malformed batches make no new claims, and a freed hold can be
claimed on a later attempt. This proves the group geometry and ownership
policy only. The user-facing paused controller still walks one real pawn
at a time and has no stock battle group-entry command.

Queued-outside actors can be assigned independently checked ground
positions instead of stacking on a single available yard point. The
preview proof finds physical ground and checks real capsule space,
planned separation, and minimum offset from the shared walkway. In the
five-request fixture, three safe inside positions and two separate
outside waiting spots pass. This is a staging certificate, not a live
squad order. Existing single-unit yard callers keep their prior defaults.

## Two-capsule physical regression

Append `--estate-serial-pair-test` to the third example (without the UI
walk option). The isolated fixture walks two genuine infantry capsules
through one shared lease. It checks that the first cannot start its exit
during the second ingress, holds both at distinct points, then walks both
outside and verifies restoration of each original collision mask. The
second admission includes the first hold and route in its layout checks,
so planning considers both physical occupancy and later egress. Route
sweeps reference the floor rather than the actor pivot. The harness allows
a bounded leg budget based on distance rather than using one fixed short
timeout for every leg. This does not install a squad order in any UI.

## Paused two-unit review

Launch the disposable walkthrough with the existing staged furnished flags
and `--estate-review-pair-ticket` instead of `--estate-review-walk-ticket`.
The review places a lead unit near the front doors and a rear unit in the
yard once at setup. Use V to take control, Space to resume, and E to open
the door. Return to RTS with V and pause with Space if needed. Keep the lead
near the center of the entry ramp and the second unit in the yard. Choose
**Enter estate with two units**. Both remain at distinct interior positions
until **Return both units outside** is pressed. The same button can cancel
an entry in progress. Return runs in reverse order to keep the path clear.

The order is restricted to this review, with no regular battle input,
reinforcement, or save changes. An unsafe doorway stops movement with the
review lock still held. Retry only after the route is clear; close the
isolated preview if the site cannot recover. No retry warps an actor.

For an automated run through the real buttons, add headless
`--walkthrough-dry-run --estate-pair-ui-test`. The test verifies closed-door
refusal, obstruction and retry, save/load deferral, two separated holds,
and return with both original collision masks. Add
`--estate-pair-cancel-test` for the cancellation path while the rear unit
is already inside the doorway.
