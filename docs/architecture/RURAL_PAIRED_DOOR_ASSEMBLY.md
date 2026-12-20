# Detached procedural paired-door assembly

`VillageHouse.make_paired_door_preview(recipe)` builds a detached,
unscaled visual source from an existing paired-door recipe. It returns a
shell, the unchanged catalog aperture, and six independently emitted mesh
parts: left leaf, right leaf and backing for each of the front and rear
entries. Face/role and per-leaf hinge pivots identify each part. Vertex
positions remain in shell-reference coordinates. To pivot a leaf, keep the
pivot fixed and transform its mesh around that point. Backing preserves the
original closed appearance and must not remain across an open doorway.

The default generated meshes do not use this path or put an assembly in the
ordinary mesh cache. No gameplay colliders, saves, or rendering in an actual
generated map are changed. The detached doors are not ready for gameplay:
real mounting must validate shell scale, actual headroom, approach grade,
swing occupancy, and collision first. The California estate survey still
rejects the stock opening.

The Godot test verifies that all nine default recipes remain cache-stable,
that the three paired-door recipes preserve the closed triangle signature
(winding, normals, colors and UVs), and that the two detached entries in
each recipe have clear center sight lines in an isolated opened visual pose.
This does not assert the standing actor fits or the whole swing is clear.

    godot --headless --script res://tests/rural_paired_door_assembly_test.gd
