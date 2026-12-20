# Generated ground wakes

Moving units use the existing normal battlefield presentation hook. The wake
starts above the rendered terrain sample, uses shallow, uneven evolving
opacity instead of the previous tan sphere, and borrows the field wind. No
new scene, UI, physical ground rule, hit outcome or external download is
involved. The original RGBA mask is built once from smooth analytic shapes
at 48×48 and shares one mipmapped texture across all wakes.

The emitted look follows the current rendered weather/surface: dry soil,
sand, damp soil, snow, road grit, or wet road. Hard painted surfaces use the
existing terrain classification, not a new driving rule. Water and surfaces
substantially above or below the sampled grade do not drag terrain dust
through a deck. The dust height and color are cosmetic, not a material or
weather simulation.

- Performance: at most six active wakes, 46 m event radius, one sprite per event.
- Balanced: twelve, 80 m, one sprite per event.
- High: eighteen, 102 m, up to two sprites within 24 m only for dry ground/sand/snow, otherwise one.

All three reuse the existing effects pool. Ground wakes stop entering at 58
total live effects, well below the shared limit of 96. They reserve no nodes
when inactive. They cast no shadows and create no depth reads or lights.
Headless budget checks are not GPU-time measurements.

Use `--stock-ground-wakes` for the previous visual on the same map. Normal
Quick test: after project import, run `--headless --path . --script
res://tests/ground_wake_effect_test.gd -- --quality=balanced --weather=clear`.
Also checked with High/snow and Performance/rain. No standalone scene needed.
