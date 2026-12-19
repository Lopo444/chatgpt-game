# Grade C live cottage pilot

`--live-grade-c-cottage` is default-off. Only the portable (`FIELD_PORTABLE=1`) temperate California
Campaign sector for seed `1735689600`, with the exact accepted v5 lot
`GeneratedBuilding_70`, transform, dimensions, existing front entry marker,
native terrain physics, and pinned public Grade C furnished art, can activate.
All other maps, unsupported shell/layouts, unavailable resources and
damaged/reloaded damaged witnesses retain stock.

The live profile compiler makes the front opening and separate slab; an apron
sampled against `HeightfieldTerrain` joins the threshold to native ground.
The ordinarily possessed infantry capsule uses these with the ordinary direct
movement tick. Press **E** while directly controlling infantry near the door.
The existing oak leaf and its box collider use one pivot; an occupied swing
refuses the change. Both change pose together, with no animation yet.
An unavailable or unrecognized leaf leaves the original visible open door,
not an invisible blocker. The side window is see-through, but solid to movement.
Furniture is decorative in this pilot. There are no new routes, AI decisions,
garrison ports or serialized properties.

The in-game canonical box and its navigation reservation do not change.
Only the nearby possessed friendly infantry receives a scoped exception to that
one stock body and an added profile layer bit. The stock shell visual is hidden
only after native fit and pinned furnished art pass. The certified side reveal
then receives the review pane. Retirement recovers a controlled indoor unit
outside before removing the separate profile and restores the stock visual.

Regular possession release from inside moves the same actor to a checked
doorstep yard pose; it never drops the exception while that actor remains
inside. The ordinary snapshot stores a checked exterior position if captured
indoors so a stock load stays usable with the flag absent. It does not
move the live actor during save. The preflight records the last validated
outside recovery pose in case every yard probe is occupied when an immediate
forced handoff occurs. This is not indoor save/reload, and that forced fallback
does not guarantee clearance from a newly moved unit. Virtual hit testing
consults the exact validated wall and door panels for this canonical building
only. The open door and window are clear, and the closed leaf and solid walls
obstruct the existing query without making a duplicate hit record or changing
the resistance rules. Visibility and AI cover scoring stay stock.

Headless checks (use isolated APPDATA):
```
godot --headless --path . --script res://tests/live_grade_c_cottage_test.gd
godot --headless --path . --script res://tests/live_grade_c_cottage_test.gd -- --live-grade-c-cottage
```
The opted-in test uses the Campaign entry route and real control adapters.
It measures continuous in/out steps, floor contacts, closed-door and solid-wall
blocking, E interaction, canonical panel hits, snapshot/restore compatibility,
possession and occupied retirement. The test
manually positions one disposable controlled unit near the site before moving
via tick; it is not a claim of foreground input/render verification.

For an isolated playable walkthrough, set `FIELD_PORTABLE=1` and open the
same exact Campaign site using the supplied launcher:

```
godot --path . --script res://tools/live_grade_c_walkthrough.gd -- --cottage-walkthrough --live-grade-c-cottage
```

This rehearsal starts paused with a friendly infantry unit selected at a
checked outside approach. Resume with Space, take control with V, move with
WASD, and use E near the door. The walkthrough uses its own save directory.
It can be checked without launching a window by adding `--headless` and
passing `--walkthrough-dry-run` after the separator.
