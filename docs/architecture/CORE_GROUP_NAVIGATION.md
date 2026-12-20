# Core group navigation

Normal RTS ground orders now form ranks along the selection's approach
rather than the world's axes. The forward rank is selected by position and
stable tactical ID, and each rank uses the left-to-right order of existing
units. A narrow A* corridor can narrow the ranks, including one-file
movement when its free lateral width is zero. The requested target remains
the anchor; the planner searches nearby cells when a desired slot is
blocked or already assigned. The local search tries at most four A* plans
per unit, keeps idle friendly occupants out of the landing cells, and
never queries unseen opponents for slotting.

Only a validated path changes the unit's old route, doorway booking, or
reservation. Mixed success therefore preserves affected units' prior path
and claims. Successful assignments use the original path and movement APIs;
save shape and physics are unchanged. Timed reservation execution is not
introduced. Replan failure no longer tears down a still-active reservation.

The generated-sector comparison used 28 infantry at a congested boundary.
Stock fixed rows assigned 10 unique endpoints; the new planner assigned 28.
A local sample was 4.0 ms stock / 1.6 ms new planning CPU wall time, not a
general FPS result. Through the actual RTS mouse order and native movement
steps, all 28 moved at least one metre closer over 100 ticks. Two other
generated maps verified 36 distinct destinations, selection-order stability,
and mixed reroutes preserving the eight denied vehicle paths and claims.
The campaign loop, scaling fixtures, and existing command panel tests pass.