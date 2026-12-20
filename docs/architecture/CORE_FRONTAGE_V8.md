# Core street frontage version 8

Fresh normal battles bind each eligible generated lot to a nearby
street. The entrance points toward its street, choosing eligible nearby
residential or service lanes when useful. A half turn simply exchanges
front and back; other corrections are constrained close to the original
footprint axis and cannot rotate a long lot sideways. Geographic source
buildings retain their authored alignment.

Garden walks, town walks, commons walks and wider service aprons use
the existing off-road access channel. The connection stops at the verge,
does not overwrite roadway, farm land class, or water, and is rejected
when it overlaps another accepted building or public green. The old
building placement, yard partition, and legacy access raster pass precede
this overlay, so the route network, plot centers, build sizes/capacity,
geometry, crop type, and terrain land use are unchanged. The new overlay
does not add structures or new collision shapes.

The existing generation version is saved. v0-v7 are unchanged; v8 adds
no fields to the save structure. The normal-battle test checked five
deterministic seeds, 311 street bindings and 38 actual building heading
corrections, multiple frontage widths, exact original plot/terrain and
land allocation, both movement route types, and exact v8 replay. The
comparison checks the actual generator and physics-ready scene; it is
not a native frame-time or visual validation.