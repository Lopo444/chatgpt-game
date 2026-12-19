# Dynamic crop fields

District farmland uses separate wheat, corn, and sunflower plots. The
existing arable paint selects the crop, and each crop has its own spacing,
height, and geometry. Standing plants sway in the wind except on the
Performance preset. Crop rows stay off roads, water, buildings and rocks.
Only nearby camera tiles generate plants; large fields use matching
ground colors at a distance. Crops are visual dressing, not collision,
concealment, or an economy.

## Seasons

A battle's creation date chooses its crop stage. June has shorter green
plants, August shows the mature crops, November shows harvest stubble,
and January has no standing crops. Southern locations shift the calendar
by six months. The stage is held for the battle (including reloads), not
advanced while you play a skirmish. Standalone battles default to August.

Use `--crop-month=1` through `--crop-month=12` to preview a specific stage.

## Rendered verification

```text
godot --path . --script tests/crop_fields_test.gd -- --weather=clear --hour=12 --crop-month=8 --capture-crops
```

Repeat with `--crop-month=6`, `--crop-month=11`, or `--crop-month=1`
to check the other stages. The fixture samples real generated plots,
checks species-specific placement and the nine-tile cap, and can save
a screenshot per crop. All geometry is original and bundled with the game.
