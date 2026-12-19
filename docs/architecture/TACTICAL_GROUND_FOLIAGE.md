# Tactical ground foliage

District maps now have a built-in set of lightweight ground plants when
the optional authored plant pack is unavailable. It includes short grass,
taller tufts, broadleaf plants, and cut stubble in harvested fields.
The optional authored plants and firs still take precedence when their
full asset set is present.

The terrain plan controls where the plants appear: roads, water and
building pads stay clear. Plant clusters follow the rendered terrain,
have no collision, and are limited to nine nearby tiles. The Performance
preset uses fewer instances, a shorter draw range and no wind animation
on the built-in foliage. Upper canopy and distant treelines are unchanged.

## Reproduce in Godot 4.4.1

```text
godot --path . --script tests/ground_foliage_test.gd -- --weather=clear --hour=12 --capture-label=after
```

Repeat with `--capture-label=before` for a no-ground-cover reference
or with `--quality=performance` for the lighter preset. Set
`FIELD_PORTABLE=1` to verify the path that uses no private art.
The test captures the same roadside and field views, checks the local
tile limit and placement, and prints short rendered frame samples.
