# Indoor traversal order pilot

The estate review now delegates its state machine to `indoor_traversal_order.gd`.
The generic controller owns ordered ingress, one physical writer, mutable
route progress, bounded step budgets, backtracking, reverse-order return,
and failure states. It has no HUD, tactical-unit or estate dependency.

A site adapter supplies a fixed set of actors and an epoch, checks their
identity, returns certified routes, verifies its portal claim, and invokes
actual physics. The estate adapter still uses the previous staging,
capsule-binding, and shared-doorway reservation code. The controller does
not infer a room limit; it accepts the roster certified by the caller. The
estate review alone keeps its two-actor fixture. Checks are scoped to that
roster and site, not to the battlefield.

Returning interleaves no physical writers. An obstructed or invalidated
site stops until valid again; it does not clear the doorway lease, free
another actor's slot, or drop collision authority. Closing the disposable
review discards the scene instead of claiming a safe exit for a live battle.
No default battle, save format, navigation mesh or inventory is changed.
A second real building still needs its own validated floor routes, binding,
and lifecycle adapter before this can ship outside the review.

## Verification

- `res://tests/indoor_traversal_order_test.gd`: independent site orders,
  a three-slot roster, signed site IDs, invalidation/retry, and rollback
  when a later arrival cannot be admitted.
- Same entry point as the estate pair launcher with
  `--walkthrough-dry-run --estate-pair-ui-test`: entry, hold, exit, blocked
  doorway, retry, and denial of save/load during movement.
- Add `--estate-pair-cancel-test`: cancel with both units already in the
  building and restore their original movement state.
- Run `res://tests/estate_pair_review_teardown_test.gd` with the same flags
  to discard the entire isolated scene while both actors are inside.
- Retest the unchanged single-unit review and staging-disabled fixture.