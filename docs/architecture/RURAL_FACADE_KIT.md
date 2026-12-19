# Modular rural facades

The first shared kit has nine named, versioned elevations. The front/rear and side walls can pick different window families within each authored palette. Each elevation reuses one cached mesh surface and the existing village trim atlas. It adds no window nodes, colliders, navigation markers, or save fields.

| Kit part | Reference opening | Geometry |
| --- | --- | --- |
| Narrow sash | 1.10 × 1.76 m | Recessed pane with an upper horizontal rail |
| Tall transom window | 1.38 × 2.08 m | Lower mullion and raised transom |
| Wide casement | 1.76 × 1.54 m | Recessed three-light casement |
| Solid timber door | 1.25 × 2.17 m | Planked leaf, horizontal rails, side hardware |
| Glazed transom door | 1.22 × 2.165 m | Existing authored village doorway and glass |
| Paired panel door | 1.62 × 2.27 m | Two recessed leaves, panel rails and paired handles |

Dimensions are in the reference 8-metre shell. A common aperture descriptor cuts the wall and fits the modeled surround. Door centers and bottom threshold height stay fixed. Window jambs or glass are visual only and do not determine the garrison's playable positions.

`rural_facade_catalog.gd` provides the fixed recipe IDs and the pure `choose(map_seed, lot_xz, profile_salt)` selector, with the salt optional. It only uses a supplied layout seed and quarter-metre coordinates. Identical layout seeds and lots resolve to the same elevation without consuming the battlefield RNG. A campaign using a different seed can build a different town; the kit does not promise a new site-persistence system. Future catalogs must not change the v1 ordering, mappings or count in place. `village_house.gd::make` uses the original silhouette and cache when no recipe is given, and exposes the generated identifier as the facade mesh instance's `rural_facade_id` metadata.

Quick tactical and dynamic campaign encounters already use the canonical tactical scene and `ProceduralBattlefieldGenerator._structure()`. Both pass the same lot coordinates and seed to this kit at the existing large-cottage entry point; there is no independent street-level strategic world renderer. Compact authored brick-house scenes, dedicated barns and farmhouses, and other city/industrial kit families are separate integration targets. The effect remains visual-only, with unchanged placement, collision, capacity and garrison openings.

Headless check:

```
godot --headless --path . --script res://tests/rural_facade_catalog_test.gd
```

The geometry test verifies the cache and nine distinct vertex signatures, recessed rays through each window profile, wall closure, a bounded centered door, unchanged original shell, and atlas binding. The maximum measured mesh was 2,694 triangles with one surface. This is a mesh budget, not a full-battle performance claim. Reused art is the existing `bld_village_trim_v01.glb`; the new profile parts are assembled in Godot and do not use third-party textures.

For a live-scene regression without a visible window, use a disposable Godot user data directory, then run the off/on pair:

```
godot --headless --path . --script res://tests/rural_facade_integration_test.gd -- --rural-facades-off
godot --headless --path . --script res://tests/rural_facade_integration_test.gd
```

The second run checks actual Quick tactical and campaign layouts against the first, including placement, collider bounds, cover, garrison ports/capacity, objective coordinates and terrain vertices. Optional `--facade-export` exports three actual placed geometries as glTF with vertex colors and UVs. The Godot ShaderMaterial does not transfer to glTF; an external preview must rebind the look.
