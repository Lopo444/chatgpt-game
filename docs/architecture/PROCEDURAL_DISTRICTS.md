# Procedural district layout v3

New procedural battles use layout version 3. The generator no longer starts every district from the same central cross: the seed selects a valley with separated hamlets, a forked village, or an offset loop. Urban profiles use a denser but asymmetric block network. Shared nodes connect the road network; the existing grading, deployment exclusion, terrain clearance and route checks still apply.

Local settlement lanes and frontages cluster buildings around junctions, with open breaks between clusters. Slightly warped, shared agricultural parcel corners produce irregular patches without opening gaps, and procedurally generated yards have varied shapes rather than identical square footprints. The existing seasonal crop renderers, materials, tactical UI and controls are unchanged. There is no new art pack or plug-in requirement.

The outer scenic mesh uses a broad seeded relief profile instead of repeated short waves. It retains the same ring and vertex counts, copies the playable seam positions and normals, and does not participate in collision or navigation. Fog and lighting are still controlled by the existing weather and quality systems.

## Saves and geographic maps

Saved battles keep their recorded district version (including 0–2), so reopening a v2 engagement does not silently move roads, structures, trees or damage. v3 uses the existing layout-version field. Unsupported versions or profiles still fail validation. The scenic mesh can look different around a restored map, but cannot change playability.

The optional Bavaria and Ukraine geographic extracts still use their supplied roads and sites when present. Without them, the named map sizes use their procedural profiles. Normal procedural battles do not depend on optional geography or graphics assets. The revised fields and yards do not overwrite authored geographic building locations.

## Validation

- `tests/regional_district_test.gd`: same-seed determinism, multiple layout families, connected roads, traversable objectives, version checks, exact prior v2 Bavaria gameplay signatures, and an older damage restore.
- `tests/procedural_district_matrix_test.gd`: small through sector maps, six seeds and five biomes, routes and deployment in forced Portable mode.
- `tests/terrain_transition_test.gd`: the scenic mesh still shares the playable border.
- `tools/procedural_district_capture.gd`: renders v2 and v3 using the same climate, seed, overhead camera and time of day. Street cameras are placed on the generated road, so their coordinates intentionally differ. The scenery pass is applied in both versions as it is presentation-only.

```powershell
& $Godot --path . --resolution 1920x1080 --script res://tools/procedural_district_capture.gd -- --weather=clear --hour=13.4
& $Godot --path . --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --script res://tools/procedural_district_capture.gd -- --procedural-extended --weather=clear --hour=13.4 --quality=high
```

One 1080p RTX 3070 visual check found the local temperate seed 442217 changed from 131 accepted lots and 40 road segments to 91 accepted lots and 32 road segments. This is an example of more concentrated development, not a fixed density target or a frame-rate result.

## Version 4: larger farm parcels and grass buffers

New battles use district version 4. On the same standard local map, the
nominal generated parcel changes from 110 × 136.4 m to 154 × 191 m:
roughly 40% wider and longer, or close to twice the planted area before
edge clipping. Compact maps get a smaller increase, and the already
wide steppe parcels gain at most 24% in either direction. Boundaries
are still seeded and irregular. Thin grass margins distinguish adjacent
parcels even when they grow the same crop.

After homes, driveways and roads are placed, crop cells within 8–12 m
of the estimated building footprint become pasture. This leaves grass
between yards and standing crops. Road channels, water markings, lawns,
driveway codes, planting seasons and map geometry are unchanged. Both
the ground shader and 3D crop rows read the same updated land-use mask.
Optional geographic extracts keep the outlines of their authored
parcels, with the same local crop setback around accepted homes in v4.

The version is stored for new engagements because field masks also
influence seeded trees. Old v0–v3 saves keep their previous generation.
On a matched v3/v4 local test seed, roads, house lots, terrain vertices
and objective positions match exactly. No new assets are required.

```powershell
& $Godot --headless --path . --script res://tests/farm_parcel_test.gd
& $Godot --path . --resolution 1920x1080 --script res://tests/farm_parcel_test.gd -- --capture-fields --weather=clear --hour=11.3 --crop-month=8
```

The fixture also checks that conversion to pasture leaves the road,
water and driveway channels intact. It verifies larger parcels and the
setback against every accepted house on the representative test seed.
