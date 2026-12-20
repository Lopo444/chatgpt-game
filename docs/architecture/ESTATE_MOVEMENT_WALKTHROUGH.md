# Estate #69 first-person movement review

This is a separate, isolated Godot 4.4.1 walkthrough. It certifies one
generated California estate (seed 1735689600, GeneratedBuilding_69) and
checks the exact render-buffer hash, canonical box transform, lot pose,
fitted facade and native terrain. Its entry script uses a disposable
campaign with a distinct save profile. Supplying the movement flag to a
normal battle without the isolated session guard does not enable the estate.

On Windows, use a disposable APPDATA directory for a separate Godot profile:

    $env:APPDATA = 'E:\PROJECT AUGUSTUS\MERIDIAN Estate Local Review Profile'
    $env:FIELD_PORTABLE = '1'
    godot --path <checkout> --script res://tools/live_estate_walkthrough.gd -- --estate-walkthrough --live-estate-entry

Resume with Space, use V to take control, and walk toward the front door.
Use E from a small step back; a character inside a door's sweep prevents
the pair moving. The door opens inward, both leaves move together, and the
rear stays closed. The doors start closed. This is a movement-only review:
stock visibility, navigation, damage and game impact routing stay unchanged.
In particular, the ordinary impact code does not use this test doorway.
Normal battles, other buildings and their saves are not modified.

Add `--headless` before `--path` and `--walkthrough-dry-run` after `--`
for a hardware-independent setup check. The separate native-controller
regression drives the regular infantry and E mapping, verifies safe
exterior snapshot/exit/retirement and retains the original Grade C tests.

## Experimental hit geometry opt-in

A separate `--estate-profile-hits` flag is available only inside the
already-isolated estate review. The regular movement launcher does not
use it. It reuses the actual wall, leaf and backing collision shapes:
the certified obstacle is checked once, outside bounds avoid the physics
query, and an eligible segment uses one ray against the dedicated layer.
Foreign hits, invalid transforms, out-of-physics use and retired/invalid
profiles fall back to the stock path. Stock navigation, save handling
and other buildings are unchanged.

The normal indexed game event recognizes closed-door coverage and a wall
5 mm above the opening, and recognizes the clear center when the leaves
and backing move out of the way. This does not demonstrate a frame-rate
gain or alter the damage rules.

## Experimental generated furnishings

`--estate-generated-furnishings` is independently opt-in in the estate
review. It pairs the existing materialized room recipe with a certified
set of simple furniture boxes on the native floor. Invalid layouts return
no prop colliders or visible furnishings; the ordinary empty estate
walkthrough remains as before. The actual estate seed chooses the farm
kitchen, with 26 collision boxes for major furniture pieces. The visual
mesh comes from the same renderer, omitting the cutaway floor and trim,
so existing larger walls and floor are not duplicated.

Godot 4.4.1 verified all three detached layouts in 12 sample plans, with
rotated aliases, sustained standing aisle traversal and table contact.
The actual isolated estate also passed normal first-person travel in and
out, table collision, paired-door operation, and safe release. There are
no changes to other buildings, regular games or saves; no window
transparency or inventory behavior is added by this option.

## Furnished-only glazing preview

`--estate-furnished-glazing` works only alongside a successfully fitted
`--estate-generated-furnishings` review. The estate preview omits just
the opaque procedural panes and retains every jamb, transom and mullion.
Ten panes replace them with twenty triangles in one surface, reusing the
shared angle-aware shader. There are no new textures, shadows, navigation or
collision shapes. Without a successfully fitted real room the original
opaque panes are not removed. The real game window hit rules are unchanged.
Godot headless verified the ten non-mullion opening samples from both
directions and the ordinary controller through the furnished estate. This
is geometry/physics verification, not a native rendered-lighting claim.

### Additional experimental window hit calibration

`--estate-window-hit-calibration` additionally requires the fitted furnished
glass review and `--estate-profile-hits`. It is not part of either ordinary
launcher. This mode uses the same compiled static panels and authored
aperture numbers, then checks the two moving leaves and their closed backing
as part of the same canonical game event. Its broad bounds avoid a detailed
query for unrelated paths. The glass remains solid for character movement.

The actual indexed estate test covers just inside and outside the top,
bottom and one jamb at 5 mm offsets, plus closed/open center door and fixed
header controls. Ordinary damage rules, visual effects, rooms outside the
pilot, and normal gameplay are not adjusted. No FPS improvement is claimed.

The calibrated window variant prevalidates its static panels at profile
installation. Bounds are grouped by wall face or role. Each query rejects
irrelevant groups and scans their stored native AABBs instead of repeatedly
validating and allocating shape rows. Pose changes or ineligible fields
still take the stock fallback. 840 reference-equivalence segments passed
(including window edge samples; nearest hit tolerance 0.2 mm).

Repeat the isolated query-cost check with the same review and calibration
flags and `--script res://tests/estate_hit_query_benchmark.gd`. On the
current Windows test machine, the 720-query median was about 81 ms for
the initial calibrated implementation, 5.5–6.5 ms after caching and grouping,
and 4.4–5.5 ms for the simpler movement-shape query. The calibrated hit count
was unchanged by optimization; the simpler path has different coverage.
This is a headless query microbenchmark, not whole-game FPS.

The estate review's manual RTS handoff refuses to leave a standing actor
inside the house when it cannot currently find a clear yard anchor. Walk
out or wait for a clear spot and retry. The isolated Campaign review also
declines saves while its active infantry is inside, before snapshot or
slot mutation; saving after a safe RTS return remains available. This
does not change normal campaigns, autosave rules, or forced teardown.
