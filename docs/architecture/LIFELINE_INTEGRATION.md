# Lifeline: collision-safe campaign reinforcement entry

A traveling campaign formation still arrives on the strategic map first.
The player chooses a tactical entry sector manually. That action now checks
every proposed spawn against native static collision, in the campaign
field's own physics world, before changing the wave, participants, or
roster. It uses the same capsule check as regular Quick Battle support.
Native collision can reject a lane the navigation grid alone accepts.
Partial entry is not committed. Existing save and roster formats remain
unchanged.

The support drawer now reports known blockers such as the battle's unit
limit or land access before offering entry controls. An overdue traveling
wave no longer reports a fake zero-minute ETA. A failed lane check is
only the last attempt, not a claim that another lane is open or that
the game will retry automatically.

## Verification

The real campaign Intercept flow with a nine-counter support formation
establishes these checkpoints using scratch saves:

- En-route and not deployable early; exact ETA and destination survive
  disk save/reload.
- Navigation accepted the whole group even though native collision
  rejected it. Relay incorrectly committed the blocked group; Lifeline
  leaves the wave unchanged.
- Loading while the formation is pending and switching into and out of
  direct control preserves the same pending formation. The test
  reinstalls its artificial physics-only blocker after reload; it does
  not claim the artificial test object is saved.
- Removing the full obstruction and leaving one blocked slot admits
  all nine counters at alternate, native-clear positions, once.
- Saving after entry preserves the ordered friendly IDs, participant
  list, roster and resource accounting; repeated deployment is refused.

These are headless gameplay, disk and collision tests, not visual or GPU measurements.
