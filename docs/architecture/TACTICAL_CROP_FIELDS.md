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

## Close-up detail and streaming

Close rows render tapered wheat heads with individual spikelets, rounder
corn stems and curved veined leaves, and layered sunflower petals and
seed disks. Wheat heads use the [University of Minnesota Extension's
spring wheat development guide](https://extension.umn.edu/agriculture/crop-production/small-grains/spring-wheat-growth-and-development-guide)
as a shape reference. No reference images are bundled.

The same plants use simpler geometry farther from the camera without
changing their positions. A small hysteresis band avoids repeated detail
switches while the camera hovers near the boundary. The Performance preset
uses the simpler models throughout. A cache retains planting transforms
for at most 24 visited tiles and discards entries when the terrain changes.
Only nine tiles remain active; the cache does not retain rendered meshes.

### RTX 3070 spot check

This fixed-camera run used Godot 4.4.1 Compatibility at 1920×1080, with
simulation paused and VSync disabled. It is not a full-game FPS claim.
The walking sample follows the same route out and back in each crop.
Active triangles count the crop meshes in loaded tiles, before GPU culling.

| Walk through | Active crop triangles, before → after | Slowest frame, before → after |
| --- | ---: | ---: |
| Wheat | 74,910 → 23,955 | 12.49 → 7.42 ms |
| Corn | 68,951 → 59,443 | 13.04 → 7.59 ms |
| Sunflower | 41,472 → 45,666 | 12.68 → 5.93 ms |

The extra close-up detail is not free: the sampled walking medians went
from 2.77–2.87 ms to 3.13–3.19 ms, while the slowest sampled frames improved.

```text
godot --path . --script tests/crop_render_benchmark.gd -- --weather=clear --hour=12 --crop-month=8 --capture-label=after
```

## Photographic surface pass

The nearby models now use a dedicated material with real crop photos.
Wheat heads are crossed cutouts from the photograph so the jagged heads
and fine bristles are visible without individual geometry. The shader keys
out the sky and uses the photographed grain pattern with the field's
warm tint. Corn gets photographed parallel veins on curved leaves.
Sunflowers use photographed color on the petals and seed disks. The
distant and Performance meshes keep the existing opaque material and
never sample the crop photos.

| Game image | Source and reuse |
| --- | --- |
| `wheat_heads_photo.jpg` | [Standing wheat in Kansas](https://commons.wikimedia.org/wiki/File:Standing_wheat_in_Kansas.jpg), David F. Warren / USDA, public domain |
| `corn_leaf_photo.jpg` | [Underside of a Corn Leaf](https://commons.wikimedia.org/wiki/File:Underside_of_a_Corn_Leaf,_2020-07-25.jpg), Cbaile19, CC0 1.0; 500-pixel upstream thumbnail |
| `sunflower_head_photo.jpg` | [Close-up sunflower head, New Mexico](https://commons.wikimedia.org/wiki/File:Close-up_sunflower_head,_New_Mexico,_U.S.jpg), NathanScientific, CC0 1.0; 960-pixel upstream thumbnail |

The runtime maps are unmodified files; the material selects the useful
regions. The additional [sunflower reference](https://commons.wikimedia.org/wiki/File:Closer_look_of_a_sunflower_head.jpg)
by Mothusi Sekhomba (CC0) is kept in the intake only.
