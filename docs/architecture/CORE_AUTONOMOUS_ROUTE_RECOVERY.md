# Core automatic route recovery

Autonomous orders from the ordinary sector decision loop have explicit movement ownership. Existing manual, possessed, linked/follower, aid and withdrawal behavior is not routed through this controller. Taking an explicit move or attack clears automatic ownership.

The controller checks up to three upcoming cells at a unit's existing decision cadence, including diagonal clearance. A changed or stalled route can request a new A* path, using at most eight recovery searches per decision slice. While an exact destination fails, AI holds its own route with a reason (blocked source, blocked destination, disconnected or identical stalled route), drops its own claims, and waits 2/4/8 seconds with stable ID offsets. A changed navigation topology lets parked units retry after one second; older grids without change metadata use normal backoff. Cost-only changes do not advance retry.

After repeated blocked-destination attempts, the AI can route to one of the eight adjacent cells instead. This is not successful completion of the original route: arriving at the substitute pauses with the original goal still tracked for later retry. Reusing the same stalled path is not treated as recovery. Temporary inability to replace a known invalid route within budget parks the unit until its next decision slice.

Open field snapshots can persist this owned goal, wait cause, remaining delays and stuck timer; older saves continue loading without an automatic recovery record. This does not change nav geometry, HUD, movement physics or quest/mission changes.

Godot 4.4.1 regression: --headless --path . --script tests/core_autonomous_route_recovery_test.gd. It uses real generated sectors, real blocker updates, A* routes, save/restore, and explicit player ownership, and deterministically tests the budget. The test measures queries per decision, not FPS.