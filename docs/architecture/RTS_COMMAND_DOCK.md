# RTS command dock

MERIDIAN keeps its command and first-person controls. This pass only changes
the presentation and the ways the player can reach existing orders.

## Layout

- **Upper left:** mini-map has a grid, camera bearing, distinct infantry and
  vehicle marks, and left- or right-click camera navigation. The roster
  below it shows deployed friendly squads and individual units. Click to
  select; double-click to center that selection. Saved numbered groups
  remain separate and keep their Ctrl/Shift shortcuts.
- **Lower left:** selected-unit inspector with health, posture or condition,
  current gear and ammo, and current order.
- **Bottom:** selected-unit cards and contextual shortcuts in the middle;
  compact order buttons on the right. Active attack-move and garrison
  modes are highlighted. The HUD's world selection marks are corner
  brackets rather than solid discs.
- **Upper right:** standalone reinforcements or campaign support start
  collapsed. The original purchase, dispatch, arrival, and entry controls
  remain inside. The mission header has a Pause/Resume button; campaign
  pauses still belong to the campaign host.
- **First person:** hides the RTS dock and keeps MERIDIAN's direct-control
  HUD, Space pause, and V return. Selection and existing orders are not
  rewritten by the HUD.

The inspiration was the information-versus-orders split and quick unit
panel in the [Men of War: Assault Squad 2 manual](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/244450/manuals/Men_of_War-Assault_squad2-manual-VIEW.pdf)
and the anchored cards and world brackets in the
[Gates of Hell: Ostfront vehicle-control tutorial](https://www.youtube.com/watch?v=0l0DxBq_CFM)
(frame at 0:12). No source game assets or icons are bundled; the dock
draws original glyphs and uses MERIDIAN's own data.

## Compact layout and hover cards

The quick roster, numbered groups and command rows now float over the
battlefield. Common and contextual orders use original icons; the unit
inspector and open support drawer keep a restrained backdrop for readability.
The inspector stays hidden with no selection, and only valid contextual
actions occupy the middle row.

Rest the pointer over a control for its name, action and shortcut. The
single viewport-local card waits 280 ms and opens just above the icon, or
below a top-edge control when there is no room above. It clamps to the
viewport, never intercepts the mouse, and closes on exit, click, or an
RTS-to-first-person handoff. The original hotkeys and order paths are
unchanged.


## Verification

```text
godot --path . --script res://tests/rts_command_dock_test.gd
godot --path . --script res://tests/rts_command_dock_test.gd -- --compact
godot --path . --script res://tests/rts_command_dock_test.gd -- --campaign
godot --headless --path . --script res://tests/rts_command_dock_test.gd
```

The rendered test checks the 1920×1080 and 1280×720 layouts, minimap
navigation, group recall, contextual order state, RTS hiding/restoring,
and the campaign support drawer in a scratch session. Set
`MERIDIAN_CAPTURES` to an existing directory to save comparison screenshots.
