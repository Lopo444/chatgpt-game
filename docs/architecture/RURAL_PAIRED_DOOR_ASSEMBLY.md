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

A caller may request a taller detached paired entry with a bounded optional
header elevation. The same aperture drives the fixed wall opening, jambs,
header and the emitted leaf geometry. The default call retains the catalog
opening; unsupported and nonfinite elevations return no assembly. The
experimental California estate (3.12 reference elevation) produces a
measured 1.33 m clear span and 2.45 m retained headroom at actual lot scale.
The standing clearance check passes this detached variant; the original
1.91 m generated door remains stock. Terrain connection and open-leaf
physics have not been qualified on the estate.

## Quick Battle smallholding fit probe

The detached front-only builder can now accept a measured source-space
finished floor and fit the two leaves and their backing vertically.
Ordinary recipes, either fixed wall face, and the horizontal hinge axis
remain unchanged. Do not compensate for a low leaf by moving the whole
assembly upward: on Quick local v5 seed 442217, lot #87, that deepens its
intersection with the fixed lintel.

At the measured #87 scale, the fitted leaves have about 8 mm clearance over
the finished floor and 9 mm under the fixed lintel. Their parked pose keeps
a 1.28 m opening. An isolated repeat on the actual generated map using the
same measured 3.30 m approach confirmed closed-door blocking, occupied-pair
refusal, and native ground to inside and back when open. The production
smallholding geometry is still stock. No regular possession, save or native
render check is implied.
