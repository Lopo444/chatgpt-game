# Building collision shape budget

The structure compiler generates simple static boxes in the building's local
space. It does not derive collision from the display mesh. Floors, ceilings,
door leaves and furniture keep their authored shapes; window and doorway
boundaries keep their authored dimensions.

A wall with multiple apertures is partitioned in two deterministic orders.
The compiler picks whichever exact partition needs fewer boxes (the original
row order wins ties). Solid space stays solid; nothing fills an aperture.
Both candidates are bounded by the existing maximum of eight openings per
face. Only the winner is instantiated in Godot. There is no new work on
each physics tick and the 96-box safety cap is unchanged.

| Verification fixture | Former boxes | New boxes |
| --- | ---: | ---: |
| One wall, four stacked windows | 13 | 7 |
| Whole shell, eight stacked windows on each of four sides | 101 (rejected by cap) | 45 |
| Existing one-window, one-door test shell, closed | 11 | 11 |

These are shape counts, not measured FPS. The test checks complete coverage
and no overlaps or invisible blockers between every authored and compiled
edge, plus order independence and unchanged validation limits. The existing
rotated doorway and floor checks still apply. Regular generation is not
switched over to multi-window shells by this change.
