# Core graphics and crop geometry

Regular battles on this overhaul branch use weather-specific key light,
ambient fill, and a regional bounce palette. Forward uses a filmic
highlight response; Compatibility preserves its existing tone curve.
Performance remains on its original path. No lights or post effects
are added. The visibility model, fog density, roads, geometry and crop
selection do not change as a consequence of the lighting settings.
Restore the earlier color response with `--core-lighting-stock`.

The close corn and sunflower blades now use continuous surface normals,
asymmetric shapes, and pointed root and tip tessellation. Corn remains
narrower with a longer twist; sunflower blades broaden and break their
rims. Their photos, material, row spacing, placement, phase and wind
inputs stay the same. Wheat and every distant mesh are byte-for-byte
stable in the comparison. The mature corn close mesh goes from 176
to 164 triangles, sunflower from 195 to 185. No far tier changes.
Restore earlier close meshes with `--core-crop-mesh-stock`.

Headless tests assert real scene lighting selection, unchanged visibility
and generated layout across three same-seed A/B cases, and mesh validity,
season gating, and count bounds. Native appearance and GPU timing are
not inferred from these tests.