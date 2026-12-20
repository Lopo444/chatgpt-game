# Threshold: generated building approach clearance

The garrison command now selects a route and an available doorway before
reserving capacity. A blocked first door no longer rejects a valid
alternate. The final short approach is checked against native static
geometry; immediately before seating, the actual standing capsule is
checked again at both endpoints and along its path. The two endpoint
checks are deliberate: a sweep alone can miss an initial overlap.

If a solid object appears on an otherwise valid approach, the unit
remains outside with collision and its booking intact. If the selected
door becomes invalid, its pending booking is canceled safely. The
existing exit picker shares the same static check and keeps its separate
dynamic-unit endpoint and spacing rules. Entrance transforms, asset
placement, save schema and the existing abstract seating positions are
unchanged. This does not enable physical interiors in every building.

The compact RTS command line shows the result of building/exit commands
briefly rather than immediately covering it with the occupancy summary.
Repeated actual attempts can show the same warning again; changing the
selection removes the previous notice.

## Validation

Two ordinary generated Quick Battle maps (81214 and 81213) reproduce
both failures on Lifeline: damage to door 0 rejected a valid alternate,
and a 6.5 cm static obstruction allowed seating across free endpoints.
Both cases pass on Threshold through the regular B/right-click command
and normal arrival check after the obstacle changes. Closing the selected
door while walking releases the reservation, leaving the live unit
outside. Existing full, partial, blocked and spaced exit cases all pass.
Campaign save/reload, RTS command display and campaign support checks pass.
Four wider procedural generation fingerprints match Bedrock's unchanged
recorded rainy controls exactly. Tests use real headless physics, not
rendered layout, GPU or FPS.
