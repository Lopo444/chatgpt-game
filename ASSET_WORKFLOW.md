# Asset Workflow

This workflow supports small, incremental Blender-to-Godot asset delivery.

## Directory structure

```text
assets/
  source/blender/
    infantry/
    vehicles/
    aircraft/
    buildings/
    terrain/
  models/
    infantry/
    vehicles/
    aircraft/
    buildings/
    terrain/
  textures/
  materials/
  animations/
  audio/
    sfx/
    music/
```

Keep source files in `source/blender`. Keep exported runtime files in the
matching runtime directory. Do not commit generated Godot imports.

## Naming conventions

Use lowercase `snake_case` and a category prefix:

| Category | Prefix |
| --- | --- |
| Infantry | `inf_` |
| Military vehicle | `veh_` |
| Aircraft | `air_` |
| Building | `bld_` |
| Terrain | `ter_` |
| Texture | `tex_` |
| Material | `mat_` |
| Animation | `anim_` |
| Sound effect | `sfx_` |
| Music | `mus_` |

Use `identity_variant_version`:

```text
inf_rifleman_standard_v01.blend
inf_rifleman_standard_v01.glb
inf_rifleman_standard_v01.tscn
tex_rifleman_uniform_albedo_v01.png
```

Use `_normal`, `_orm`, `_emission`, or `_height` suffixes only when a texture
is a separate map. Do not add dates or contributor names.

## Blender-to-Godot export

For static models:

1. Use metric units with 1 Blender unit equal to 1 meter.
2. Apply transforms and modifiers before export.
3. Export selected objects only.
4. Export glTF 2.0 Binary (`.glb`) with `Y Up`.
5. Include meshes, UVs, normals, tangents, and materials.
6. Embed textures when the asset is intended to be standalone.
7. Exclude cameras, lights, and unrelated objects.
8. Keep the source `.blend` and exported `.glb` at matching versions.

For skeletal assets:

- Export the required armature and mesh together.
- Export only required NLA tracks or actions.
- Keep animation names stable and lowercase.
- Use one exported file per character or one clearly named animation package.

Use Blender's triangulation option when the mesh requires predictable topology.
Do not add LODs, collision meshes, or additional variants until a scene needs
them.

## Godot integration

- Import `.glb` files through Godot.
- Create a wrapper `.tscn` for reusable assets.
- Do not edit generated `.godot/imported` files.
- Use the wrapper scene to configure scale, material overrides, and collision.
- Keep simulation code independent of asset paths through the future asset
  registry.

## Placeholder policy

Add a placeholder only when it is required to validate a scene or workflow.
Use one neutral placeholder per required category, not a large set of variants.
Replace placeholders with authored assets in a focused PR.

## Asset review

Before merging:

- Open the wrapper scene in Godot.
- Check scale, orientation, missing resources, and material appearance.
- Verify animation playback when applicable.
- Confirm source and export versions match.
- Confirm the PR does not include generated imports or unrelated files.
