# Grade C furniture collision (opt-in)

The existing California Grade C live cottage can additionally use
`--grade-c-furniture-collision`. This flag alone does not activate the cottage.
The exact validated published art, site, and floor fit remain prerequisites;
unsupported geometry, invalid parameters, or a failed compiler return the
ordinary live-cottage collision profile instead.

Sixteen static shape parts are derived from the existing table (top, apron and
four legs), three L-counter sections (base and top per section), and hearth
(cheeks, lintel and mantel). The floor datum is applied once to the original
finished-floor-relative descriptor. The under-table space, hearth recess,
flush hearth pad, loose furnishings and tabletop clutter do not become solid.
These shapes use only the existing dedicated possessed-infantry profile,
and do not join the canonical optical/obstruction plan, navigation, or saves.

With isolated app data, the first command requires both options; rerun without
the last option to compare ordinary live behavior, and with the furniture option
alone to confirm normal fields remain untouched.

```
godot --headless --script res://tests/grade_c_furniture_collision_test.gd -- --live-grade-c-cottage --grade-c-furniture-collision
```

The test uses the real California Campaign deployment and controller path,
with a disposable actor positioned at the lawn approach before movement. It
checks standing capsule contact with each major furnishing, free space under
the tabletop, continuous travel through the doorway to the central interior
and back, the ordinary closed-door and retirement suite, and default fallback.
No native display or rendered fidelity check is implied.
