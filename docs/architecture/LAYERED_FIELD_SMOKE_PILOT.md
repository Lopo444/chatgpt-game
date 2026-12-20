# Layered field smoke pilot

`--layered-field-smoke` opts into an original shared 96x96 opacity texture
for nearby presentation-only puffs. Distant spawns and ordinary runs keep
the original radial mask. Texture choice happens once when a puff is
created, so a camera move cannot swap the image mid-life. Flashes, marks,
normal sound routing, the pool ceiling, simulation RNG, collision,
game visibility/AI and save state are not changed.

Reference for presentation direction only: Offworld's
[Squad infantry overhaul overview](https://www.joinsquad.com/archive/infantry-combat-overhaul-10b70).
No game assets, sounds, animations, or shooting parameters were copied.

The neutral preview compares sprite artwork, not the appearance of a
Godot battle. After visual feedback, the new smoke uses an offset wispy
envelope with a softer center instead of dense radial cotton texture.
Validate in the native renderer over bright and dark terrain, near and
distant, then compare frame percentiles at the same particle count.

Test the opt-in lifecycle with `tests/layered_field_smoke_test.gd` on
and off, and mask consistency with `tests/soft_smoke_mask_test.gd`.
