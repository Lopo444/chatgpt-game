# Core squad objective assignment

Regular generated battles now spread uncommitted AI squads across eligible objectives. Previously each squad independently preferred its nearest point, so adjacent squads repeatedly selected the same place regardless of friendly workload.

- The allocator considers loaded, deployed, non-detached infantry squads. A squad needs at least one automatic, unsheltered, unpossessed member without a player waypoint. Existing local defense/regroup posts take priority. Detached infantry and vehicles retain their old choice logic. Manual and assisted waypoints stay outside allocation.
- It starts from the existing objective-distance and operation-order cost. Each already allocated friendly squad increases the point's score by 48 distance-equivalent units, capped at 144. A previous valid assignment gets an 18-unit discount to avoid churn over small movement. There is no hard unit or squad cap per objective.
- Decisions are deterministic by team and squad ID, using the lowest available member ID as the position reference. Tasks resolve to existing routes on the existing staggered decision schedule; no new navigation job, sensing, reservation, AI movement step or per-frame objective scan was added. In-flight orders are allowed to complete before normal replanning.
- The optional snapshot field stores sorted [team, squad, objective index] rows, not node references. Older saves rebuild from the live roster. Captured/guarded points, retreat state, possession and unavailable teams are evaluated at the next automatic decision.

Repeatable Windows Godot 4.4.1 check: use `--headless --path . --script tests/core_objective_assignment_test.gd`. The test runs two normal generated seeds, compares the original independent choices, checks stable replay and older saves, captures an objective and tests controlled actors, and advances native field ticks on actual planned routes.

This adjusts fictional game-agent workload, not physical movement, hit rules, building occupancy or player controls. Distance is not a path-length estimate; a chosen objective still needs existing path generation to succeed.