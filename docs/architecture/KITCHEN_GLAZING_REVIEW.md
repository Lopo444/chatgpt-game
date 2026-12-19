# Grade C kitchen glazing review

This disposable, default-off viewer compares the already open window in
the exact reviewed furnished Grade C California cottage with one optional
visual pane. It does not alter battle/menu entry points, indoor traversal,
line of sight, collision, navigation, saves, or the existing opaque windows
on the buildings that have no loaded rooms.

The viewer uses California sector seed 1735689600, GeneratedBuilding_70,
existing terrain and lighting, and the established 2,968-triangle Grade C
asset by pinned digest. It rebuilds the original survey/grade profile and
requires the original solid side collider to stay active. The window visual
is a true 1.14 x 1.02 m rectangular frame; the one new two-triangle,
double-sided blue-gray pane stays 6 mm inside the clear perimeter. It uses
soft alpha blending from 0.12 looking straight on toward at most 0.41 at a
shallow angle. No refraction, material texture, transmission simulation,
emission, new light or shadow caster is involved.

Headless checks verify bidirectional visual clearance (50 rays), solid
surround controls (40 rays), a sightline to a real furnished interior
surface, and the same solid gameplay collider before and after attaching
a collision-free visual pane. The checks make no GPU timing or pixel claims.

    godot --headless --path . --script res://tools/kitchen_glazing_review.gd
    godot --headless --path . --script res://tools/kitchen_glazing_review.gd -- --kitchen-glazing-review-v1
    godot --headless --path . --script res://tools/kitchen_glazing_review.gd -- --kitchen-glazing-review-v1 --weather=overcast

Native capture is a separate manual action under the existing small
right-display/no-focus guard and isolated Windows APPDATA. With an
authorized no-focus project isolate and the guarded launcher, pass
`--kitchen-glazing-review-v1 --capture`, with optional `--weather=overcast`.
The tool rejects headless pixel capture. It writes four 1920×1080
`meridian_kitchen_glazing_<weather>_<outside_in|inside_out>_<open|glazed>_environment_only.png`
files per run, with no figure, ordinary input handling or primary display focus.

Optional `--grazing` adds an outside grazing open/glazed pair, six frames
per weather total. Its camera is chosen only after a sightline crosses
both actual aperture faces at 61–70° to the window normal and reaches a
real interior triangle. This exercises the broad cool sheen separately
without increasing straight-on opacity.

Native Godot 4.4.1 Compatibility samples preserved about 88% of straight-on
table-to-wall contrast in both clear and overcast. Clear and overcast
outer-wall and outer-oak control samples were pixel-identical. The
grazing frame near 66 degrees shows a stronger cue. This does not validate
overlapping transparent surfaces or a moving camera across the pane;
require a separate depth-order sweep before broadening beyond one window.
