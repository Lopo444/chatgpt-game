# Phase 6C weapon sources and local rebuild

The owner supplied these archives locally. Keep the original attribution with the converted assets. The linked pages identify the works as Creative Commons Attribution. See the [CC BY license terms](https://creativecommons.org/licenses/by/4.0/) and confirm the exact version against the original download record before distribution. The archive hashes identify the copies used here. No source archive, texture, rig, generated mesh or render belongs in Git.

| Source and author | Local use and modifications |
| --- | --- |
| [M4A1 SOPMOD BLOCK II](https://sketchfab.com/3d-models/m4a1-sopmod-block-ii-913227f6ef3d46c2bc4d19cf42aa444a) by blarg | Reoriented and named the receiver, rail, barrel, muzzle devices, magazine, controls, stock, optic and laser. Removed loose duplicates. Added a game-side aperture, attachment visibility, finish variants and grip offsets. |
| [9mm Pistol - Beretta 92X Performance](https://sketchfab.com/3d-models/9mm-pistol-beretta-92x-performance-f911b1bfc1c44fabb66ee03f34aeed63) by Hitansh 3D | Retained one pistol assembly, baked a common bore frame and drove trigger, slide, hammer, catch, sights and magazine group from the game. |
| [M4 - FPS Weapon Animations Pack (v.1)](https://sketchfab.com/3d-models/m4-fps-weapon-animations-pack-v1-662fc74dda2646cfb48fc610705768ef) by BarcodeGames | Evaluated the idle action at source frame 226 and separated the glove and arm meshes by side. Retained rig and actions in the local editable source. Runtime motion is procedural. |

All three assets use resized color and normal textures. The firearm maps use packed occlusion, roughness and metallic data. No new recorded sound assets were acquired.

## Archive identity

```text
m4a1-sopmod-block-ii.zip  76af56ca7ea94e9b0a64d07ac07456c7ab272a56b10adb5c69ea6f1c26e129b1
9mm-pistol-beretta-92x-performance.zip  f5bed6e44072a1601c02202f3d25651f2453a49f18f447da62cd490e9218e58d
m4-fps-weapon-animations-pack-v1.zip  f67898c40c84104d872303a61dde2ce23ff1e8a7d0cbf9ad3d976f3747a9afc8
```

## Rebuild on an authorized local machine

Run from the project root against a fresh staging folder. The texture step needs Python and Pillow. The Blender step uses Blender's own modules and disables script auto-execution. Set the three executable variables to local binaries. This build used Blender 5.3 and Godot 4.4.1.

```powershell
$env:FIELD_ARM_SOURCES = 'C:\WT MODELS'
$env:FIELD_ARM_STAGE = 'C:\workspace\6cwork'
& $Python tools/build_field_arms.py
& $Blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/build_field_arms.py
& $Godot --headless --editor --import
& $Python tools/build_field_arms.py --mipmaps
& $Godot --headless --editor --import
Copy-Item docs/phase6c_assets.md assets/local_detail/arms/CREDITS.md
```

The first step stages FBX files and source textures. Blender saves editable scenes before evaluating transforms and stripping texture references from the export copies. The scenes use the staged texture folders for relinking. Keep those folders or the source archives for future edits. The generated GLBs and image maps live in the ignored local detail directory. Keep the import sidecars for private transfers. The Godot import generates LODs, shadow meshes and missing tangents, including parts whose source polygons prevent Blender tangent export. Missing detail packages fall back to the earlier view and the portable path keeps its original reduced presentation.

## Family conventions

Use meter-scale meshes with a shared local frame at the receiver, bore along Godot negative Z, up along Y. Preserve UVs and material slots. Name exported objects with the FP_ prefix and unique part names. Bake transforms only on the evaluated export copies. Define sockets in that frame. The procedural animation uses offsets from the rest assembly. Separate moving parts and author local hinge points for any new pivoting controls.

The material keys name color, normal and ORM files. Colors use the albedo slot. Normal data and ORM channels are sampled as data. Red holds occlusion, green roughness and blue metallic. The rifle uses neutral occlusion where no separate source map exists. Do not invent darkening in the color map. The JSON surface presets cover coated steel, anodized aluminum, polymer, rubber, glass, painted metal, concrete, wood, soil and vegetation. The field generator keeps its own existing surface library.

To add a configuration, reuse the inventory weapon and receiver. Specify the stock, handguard, barrel end, kit, finish and optional sight, zoom and muzzle offsets in weapon_families.json. Put the matching configuration ID on a package in field_packages.json. The family defines magazine and slide part groups. New mesh groups need corresponding named export parts and an animation binding when their motion differs. Fire selectors, cadence, recoil and the third-person clip are handling data. Magazine capacity, ammunition, damage and supply continue to come from the game loadout. Validate both the close model and the lower-detail sockets. Add an inventory definition only when the simulation actually issues a distinct weapon.
