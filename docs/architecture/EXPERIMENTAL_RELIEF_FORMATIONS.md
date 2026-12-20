# Isolated procedural relief formations

The prototype adds small directional rises and swales influenced by a
separate map-seeded stream. The terrain contours are sampled after the
district chooses its lots, roads, water, and crop, so the underlying
placement and land-cover streams do not change. Existing foundation
grading still runs last. A distance taper protects road and stream
centers and fades the formation into their surrounding grade.

This is doubly gated: the caller must opt into an isolated review session
with the scoped engine marker and pass `--terrain-relief-formations`.
The flag alone leaves a normal battle unchanged. Do not turn the prototype
on for saves or apply it to older layouts. The current large- and
local-field seeds changed relief by up to 0.92 m; the small field changed
by up to 0.13 m. These are prototype ranges, not calibrated design targets.

Run `res://tests/experimental_relief_formations_test.gd` with
`--terrain-relief-formations` headlessly. Three on/off scenario pairs
passed exact land-use raster, road layout and crop selection, protected
road/stream grading, deployment, and infantry and vehicle routes.
A matched native visual and frame-time test is still required.
Native test: run `Run MERIDIAN Terrain Relief A-B.cmd` on the workstation.
It generates stock and experimental terrain with two matched camera poses
and clear weather, then records ABBA frame intervals and 1080p screenshots
with the ground-finish shader pilot disabled. The dry launcher verified
camera clearance, equal land use, and a 0.76 m forward witness on each
seed. The dry run is not a native rendering or FPS result.
