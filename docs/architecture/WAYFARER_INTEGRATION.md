# Wayfarer: clear exits and coherent field effects

Wayfarer extends Nightfall's regular Quick Battle and campaign entry points in Godot 4.4.1. No scenario, asset binary, renderer default, or save schema was added.

## Player-visible changes

- The ordinary RTS X command disperses selected garrison members into separate free exterior spots. A candidate uses the actor's native standing capsule and must be reachable from the existing exterior anchor without sweeping through solid static geometry. Units without a safe slot stay inside with their seat, route reservation and collision state unchanged. Successful and partial outcomes use the existing status text; input order does not decide which unit gets a scarce slot. This does not turn decorative shells into walkthrough interiors or register a new live single-file crossing.
- Pending world cues now use the battle clock, not the number of camera redraws. A pause cannot consume an arrival and spawn new cues, resume does not replay the time spent paused, and an old first-person flash cannot remain lit when leaving that view. Persistent world cues retain their identities. Visible streaks use the same two world endpoints and one shared mesh instead of rebuilding mesh surfaces per visible instance every render frame. The feature does not alter damage, control, simulation outcomes, or visibility rules.

## Evidence and scope

- Existing generated houses on seeds 81214 and 81213 reproduced the old stacked doorway placement. The replacement yielded 3.2 m between two same-door exits and 1.6 m nearest separation from a live occupant of the old doorway point. Solid blockers, a 6.5 cm wall with an empty far-side slot, and partial evacuation with reversed selection exercised real collision and normal X input.
- In the same Quick Battle pause fixture, a paused redraw consumed a pending cue and spawned seven visual objects on Nightfall. Wayfarer consumes none. Balanced, Performance and High preserved IDs across the pause, advanced exactly one tick on resume, and passed full expiry, bounded reuse, and shared-resource checks.
- This is primary game-logic/physics verification on the Windows checkout. Headless resource and endpoint assertions are not native raster inspection or an RTX 3070 frame-time result.

## Technical references

- [Godot 4.4 direct space queries](https://docs.godotengine.org/en/4.4/classes/class_physicsdirectspacestate3d.html): use a separate start overlap query because a shape cast ignores existing overlaps.
- [Godot 4.4 mesh instances](https://docs.godotengine.org/en/4.4/classes/class_meshinstance3d.html): one mesh resource can be used by many instances.

For exact mechanics see GENERATED_GARRISON_EXIT.md and FIELD_EFFECT_LIFECYCLE.md.
