# Squad objective failover

A free squad leader is the reachability witness for its actual assigned
point. Followers keep their ordinary lanes. A second genuine dispatch
failure against the same point at the same navigation revision
quarantines that point for the squad. When allocation chooses an
eligible alternative, a short stable hold prevents allocation load
from immediately switching it back. If no objective is eligible, the
squad holds instead of falling through to the same rejected goal.
No candidate-search jobs are added; the replacement is proved by the
ordinary route dispatch. A topology revision can reopen a rejection
after a short grace period.

Only failed, parked objective-owned retries can be retired when their
claim changes. Player intent, escorts, direct control, retreat and
defensive priorities keep their existing behavior. Temporary waiting
for the path-query budget or a blocked source is not objective failure.
A nearby route that already puts its leader in the capture radius is
not rejected. The four-entry per-squad rejection history, the
substitute hold and tagged retry evidence survive JSON save/replay
with bounded TTLs. The loader accepts the prior claim and retry rows.

Verification entry point: res://tests/core_squad_objective_failover_test.gd.
It uses a real generated field, seals the ordinary squad claim's grid
cell, observes actual retry outcomes, checks the normal dispatcher
adopts a different reachable route, compares save restoration and
player intent, and checks that allocation does not issue A* for
candidates. Also rerun the preexisting objective assignment and
autonomous route recovery tests. Test execution is owned by the
integrator, not this implementation branch.
