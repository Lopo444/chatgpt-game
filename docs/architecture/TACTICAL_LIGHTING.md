# Tactical lighting

MERIDIAN remains a Godot 4.4.1 project. The default renderer is still Compatibility.
Unreal Engine's Lumen is not included. No external art, plugins or renderer migration are required.

| Launch configuration | Lighting |
| --- | --- |
| Default / Balanced | Subtle biome-tinted ambient fill and a local depth-masked sun-shaft pass in clear low sun. The fill approximates bounce; it is not GI. |
| Performance | Original ambient and distance fog, with no new shaft pass, SSIL or volumetrics. |
| Forward+ High | Godot's half-resolution screen-space indirect lighting (SSIL) adds local color bounce. Shadowed volumetric fog adds shafts in suitable clear light; existing volumetric weather remains available. SSIL cannot bounce light from off-screen geometry. |

The compatibility pass draws just a screen-space quad around the sun with six depth taps per covered pixel. It skips overhead views, cameras facing away, cloudy weather and inactive battle viewports. It uses opaque depth, not simulated visibility or physics; transparent particles do not occlude it. High uses existing shadow maps for volumetrics, shorter clear-air fog range and shallow SSIL fade distances. It does not add world-scale voxel GI or change battle vision.

Launch optional High with the local Godot executable:

```powershell
& $Godot --path . --rendering-method forward_plus --rendering-driver vulkan -- --quality=high
```

At ordinary editor launch the game still uses Compatibility. Setting `--quality=high` alone does not change the renderer.

## Reproduce the rendered comparison

Create `tools/reports` if missing, then run from the checkout:

```powershell
& $Godot --path . --resolution 1920x1080 --script res://tools/lighting_capture.gd -- --weather=clear --hour=7.35 --quality=balanced --lighting-sector --capture-label=balanced
```

Use the same command plus `--field-lighting-off` and a different label for the baseline. For native High, put `--rendering-method forward_plus --rendering-driver vulkan` before the separator, and change the quality argument to `--quality=high`. The tool renders the same canopy and RTS views and reports median and p95 frame intervals. This is a fixed-camera lighting check, not an active-battle FPS benchmark.

### RTX 3070 check

Godot 4.4.1, 1920x1080, 180 steady-state frame intervals on the same
forest-sector camera after an 80-frame warm-up:

| Renderer | Median off → on | p95 off → on |
| --- | ---: | ---: |
| Compatibility / Balanced | 2.50 → 2.56 ms | 3.51 → 3.13 ms |
| Vulkan / Forward+ High | 4.24 → 4.68 ms | 5.33 → 5.57 ms |

The High baseline keeps its pre-existing forest volumetric fog. These are
single representative runs, not maximum battle load or guaranteed FPS.
See Godot's [Environment reference](https://docs.godotengine.org/en/4.4/classes/class_environment.html)
for SSIL and volumetric fog.
