# Contour integration

Regional surface-height queries now reuse the base visual sampler's already calculated cell for a sparse deformation lookup. The pristine and non-regional paths, geometry, materials and damage records are unchanged. Both regional paths use the same normalized grid and exact clamped cell selection. This removes a duplicate coordinate conversion on unmodified points after the first deformation, without adding a persistent cache.

## Windows verification

Run `tests/contour_surface_test.gd` with Godot 4.4.1 headless. Two ordinary generated local maps (temperate 81210 and forest 81213) exercise 71,992 positions each, before and after one real soil deformation. Queries include random locations outside bounds, near grid ties and around the deformation; each damaged map includes 407 witnesses where refined height actually differs. The test compares serialized float bytes to the original lookup and measures the production call in a separate warmed loop.

A/B/B/A separate processes, nine timed iterations per case; averaging the two per-process medians, the damaged batch dropped from 55.91 to 43.24 ms (temperate) and 55.52 to 42.21 ms (forest). Pristine observations ranged from 34.9 to 38.1 ms and follow the unchanged code path. This is CPU lookup timing, not a frame-rate or GPU measurement.

Godot headless in this configuration uses a dummy renderer. The existing native review opens a real window; a focus-neutral native capture path was not verified. During an attended pass, compare both angles across the edited region and its neighbors, then move the camera through the road/grass edge to catch mip shimmer or material transition discontinuities that data checks cannot see. No visual quality or 30 FPS claim is made by this change.
