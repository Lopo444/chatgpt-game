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
