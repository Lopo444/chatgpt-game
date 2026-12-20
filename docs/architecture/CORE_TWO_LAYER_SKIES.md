# Core two-layer skies

Ordinary Balanced/High battles use one deterministic 128x128 mipmapped
RG8 weather atlas, built once per map. The two projected layers have
different path scales and are oriented by the existing seeded wind.
Their mass, softness and underside respond to clear, overcast, rain,
fog and snow. The apparent sunlight rim fades through cloud mass.
The horizon remains coupled to the existing field fog palette.

The new path uses two texture taps in the visual sky branch and no extra
render pass. It does not modify weather selection, precipitation behavior,
fog extinction, tactical visibility, terrain or land use. The cubemap
continues to use the simple base gradient. Performance builds no atlas
and uses the original inexpensive sky. `--core-sky-stock` temporarily
restores the original cloud calculation. Nothing is added to saves.

Three normal seeds passed an exact new/stock/Performance comparison of
terrain, cover raster and visibility. The test also checks deterministic
atlas bytes and a maximum 44 KB of mipmapped atlas data. Headless tests
verify allocation and binding, not GPU rendering or native visual quality.