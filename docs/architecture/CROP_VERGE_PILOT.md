# Crop-to-meadow verge pilot

Enable the isolated presentation experiment with the Godot user argument
`--crop-verge-blend`. The default and Performance keep their stock
presentation. The authored field IDs, crop species, prairie texture identity,
grass and crop instances, terrain mesh, routes and saved state do not change.

The shader only blends the close, genuine interfaces between an unmarked
cultivated cell and a cardinally adjacent regional meadow cell. It skips
roads, access paint, shores, arid/snow surfaces and legacy untyped fields.
Both texels retain their original classifications. The blend samples the
existing metre-scale regional grass photo with explicit derivatives, retains
some finished soil detail, and does not add textures, materials or draw calls.
Only fringe pixels may read extra data; this is not a benchmark result.

Verification uses a disposable Godot user-data directory, with FIELD_PORTABLE=1:

    godot --headless --path . --script res://tests/crop_verge_binding_test.gd
    godot --headless --path . --script res://tests/crop_verge_binding_test.gd -- --crop-verge-blend
    godot --headless --path . --script res://tests/crop_verge_binding_test.gd -- --crop-verge-blend --quality=performance

The first two runs compare all three standard Quick crop assignments and an
actual route witness. Native Compatibility snapshots were also checked on
Quick corn #442217 and California sunflower #1735689600, from eye height,
close detail and a tactical camera. These captures are not a frame-pacing
or cross-GPU benchmark.
