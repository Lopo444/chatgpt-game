# Core district generation version 6

New normal Quick Battle and Campaign sectors use v6. A separate deterministic
seed produces broad ridges, shelves, and swales with climate-specific scale,
rather than using a scenario or a flag. The terrain is sampled on the actual
mesh after the district chooses roads, stream corridors, and lots; the same
terrain triangles feed grounding, collision, placement, and navigation.
Existing foundations are applied last. A distance taper protects road and
stream grades and merges the mesh into its original backdrop at the edge.
Urban districts and geographic extracts retain their original relief.

The terrain finish follows the same derived heightfield by default on v6
Balanced/High, with no bake or fetch on Performance. It does not introduce
new material types or multispecies fields. Earlier versions require the
old finish opt-in. The save records carry the existing district version and
profile; no migration is needed. The full engagement and terrain validators
accept v6 but not unknown versions. Existing district v0-v5 snapshots stay
pinned to their original generation path.

Validation: five real procedural seeds (temperate, forest, desert, snow)
retain the approved road layout, stream and road centerline grade, land-use
raster, crop family, deployment, and foot/vehicle routes; v6 JSON terrain
replay restores exact vertices; three v5 seeds match recorded SHA-256
geometry digests. Regional historical references and district route matrix
run independently. Old explicit estate/cottage terrain diagnostics continue
to pin v5; normal unsaved generation has no scenario dependency.