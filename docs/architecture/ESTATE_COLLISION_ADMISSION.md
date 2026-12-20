# Estate cottage collision admission survey

California Campaign seed 1735689600, lot GeneratedBuilding_69, estate facade.
Run the read-only survey on Godot 4.4.1 with isolated user data:

    godot --headless --script res://tests/estate_collision_preflight_test.gd

This is the actual generated lot, not the cutaway room fixture. The displayed
single mesh blocks 98/98 samples over the two door openings; 98/98 adjacent
solid-wall and all nine central base controls also hit. The paired leaves and
dark backing are baked into the mesh. The fixed entrance geometry was sampled
again without reaching that backing. At the current site scale the lower of
the two measured center clearances (1 cm sampling) is 1.91 m above the visible
plinth, while the live standing infantry capsule reaches 2.30 m above its
motion origin. Raw catalog width before jamb deductions is 1.50 m.
The current estate remains stock; no artificial walkthrough or empty view
was installed. To qualify a real variant, separate the door geometry, author
a fitting header/threshold and floor, and test a normal actor on surveyed grade.

The reusable standing-clearance check admits one upright centered capsule
only. It uses its actual width, height and offset, with a 2 cm jamb/header
margin. Grade C calls it before registering the actor's collision exception,
not on each tick after entry. It is a conservative preflight, not proof of
door swing, terrain fit, or route clearance.

## Compact wall benchmark

A separate headless Godot 4.4.1 microbenchmark used 96 paired synthetic shells,
with open centered doors and stacked windows. The old horizontal partition
produced 2,208 shapes; the compact partition produced 1,824 (17.4% fewer).
Solid coverage matched across 1,001 volume cells and the 20,736 synthetic
ray checks per pass had identical hit/miss results. Eight balanced passes gave
32.54 ms old and 32.59 ms compact median, within run-to-run noise. This shows
fewer physics shapes in the fixture, not more FPS or a verified load-time win.

## Detached approach survey and movement

Lot #69's front can accept a 1.80 m long, 1.40 m wide approach under the
straight-ramp survey limits, with a 13.2% slope, 31 mm maximum variation at
the toe and no sampled terrain intrusion. The rear surveys at 1.30 m and
28.5% slope; no rear traversal was tested. The bounded sampler rejects
excess slope, uneven joins, nonfinite samples and terrain protrusions.
The builder uses one simple convex collision hull.

A disposable character body using the actual deployed infantry shape and
offset moved from the native heightfield up the front ramp onto a detached
deck. It touched both ramp and deck; the largest sampled vertical movement
per physics step after settling was 7.6 mm. Only the disposable capsule
ignored the stock whole-building collider. The original building's visual,
door and collider stayed unchanged. This verifies the approach, not a
production walk-in estate or acceptance of the complete doorway swing.

The follow-up compound diagnostic adds a bounded box shell with the measured
front opening and the two actual scaled estate meshes/colliders to the same
detached approach fixture. Closed leaves stop that disposable capsule before
the threshold. Opening both leaves clears the route: the same capsule moves
from the native yard, up the apron, through the frame and back onto native
ground under gravity. The compound test does not alter the real shell,
instantiate the fitted interior during a normal battle, replace an equipped
unit's route logic, or treat any painted/visual seam as a gameplay surface.

A separate one-box backing reproduces the existing closed visual seam. In
the compound test it is mounted as a sibling of both leaves and switches
with a successful atomic pair toggle. With the doors shut, a direct Godot
physics query through the center hits that backing. Opening hides it and
clears its collision layer; the center clears while a query 5 mm above
the fitted opening still hits the shell. A displaced backing refuses the
transition rather than altering one or both doors. This validates detached
physics, not integration into the normal game's impact or damage pipeline.
