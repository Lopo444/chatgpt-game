# Core rain surfaces and stream current

This is a presentation change in the regular battlefield generator, with no added scenario.
The terrain uses the existing wetness, land-use, gradient and concavity signals. Near the ground in rain, compacted front paths and road shoulders can pick up a thin blue-gray sheen; crop soil gets the effect more weakly. Snow, arid ground, water, newly disturbed ground and the regional grass identity remain unchanged. Wide overview and Performance retain the existing look.

The geographic stream atlas retains the original signed-distance water mask and uses a separate, transient RGBA8 texture (maximum 512 × 512, 1 MiB) only on maps with actual flow lines and only outside Performance. It stores local tangent and the sine/cosine pair of distance along each connected stream. Close pixels interpolate it smoothly; distant terrain and no-current pixels use the existing filtered-water path. The older water plane follows its local strip axis and requires no atlas. Surface registration, routing, weather visibility and terrain are unchanged.

Headless A/B: tests/core_wet_ground_test.gd, with --weather=rain --quality=balanced, optionally --core-stream-stock --core-puddles-stock, and independently --quality=performance. The geographic leg uses the existing local Bavaria data if installed; the normal small battle and synthetic curve run without it. Headless tests verify parameter binding, flow mapping, budget, and compare geometry and route signatures, not rendered appearance or GPU time.
