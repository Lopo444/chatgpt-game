# Formation integration

In the RTS view, select two or more friendly units and press **F8** or click the
formation icon on the compact orders dock. The icon and its hover card show
the active choice. Right-click ground to issue a normal Move or Attack Move.

- Auto preserves the existing planner's balanced ranks.
- Column prefers a narrower group, up to two abreast.
- Line prefers wider ranks, up to eight abreast where terrain allows.

This is a preference for subsequent player ground orders, not a command to
reposition units immediately. Existing path and reservation commit rules
remain in effect, including partial acceptance when no replacement exists.
The planner may compress the requested frontage for a narrow route. When
that happens, the existing order receipt reports it in its hover details
without replacing the accepted or retained counts.

Non-Auto mode is stored as optional battle snapshot data; old or malformed
snapshots restore Auto. This is not an engine update or a new scenario.
Generated terrain, unit locomotion, and first-person controls are unchanged.

The headless regression invokes the normal RTS key and button handlers,
issues ground clicks, confirms distinct and exact assigned destinations,
checks the compact control's fit at 1280x720 and 1920x1080, and covers
snapshot restore and legacy fallback. On seed 81214 and forest seed 81213,
a six-unit open order resolves to 2/3/6 lanes for Column/Auto/Line;
both maps also have a real terrain-constrained Line order.