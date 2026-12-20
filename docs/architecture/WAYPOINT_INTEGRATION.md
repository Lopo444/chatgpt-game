# Waypoint integration

Normal generated battle ground Move and Attack Move use per-unit assigned
formation endpoints. If an accepted endpoint becomes blocked, general route
recovery can find a nearby open cell. Previously it committed that route and
its reservations but kept the original movement goal, creating an unchecked
last leg toward the blocked cell.

Explicit player ground orders now validate that the assigned endpoint cell is
open, do not replace the route or reservations on rejection, and carry the
original exact point on a successful replan. An empty A* tail only succeeds
when the pawn is already in the open destination cell. The existing stall
detector and 2.5-second per-unit retry cooldown are unchanged. Initial group
allocation, other replan callers, native collision and save format are unchanged.
Stop now clears the movement state and releases existing route reservations.

The regression triggers the actual right-click handler in ordinary generated
battles on 81210 (Move) and 81213 (Attack Move). It refreshes a temporary
routing footprint and primes the existing stall clock to exercise a
deterministic recovery pulse. On stock this changed the route end from cell
(28,45) to (28,44) and mutated the route/claims on both seeds. Candidate keeps
the exact route and existing claims without running A* for the blocked goal,
then accepts the original endpoint on the next eligible retry after reopening.
Native character ticks verify arrival; this is not a player-facing scenario or
a natural stall-duration benchmark. Same-cell and explicit Stop checks cover
the empty-tail and cancellation paths.