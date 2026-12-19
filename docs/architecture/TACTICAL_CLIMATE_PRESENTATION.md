# Tactical climate presentation

The climate pass replaces the shared generic panorama with per-biome sky gradients. The sun direction still comes from established weather and time; low light warms the horizon, while weather keeps separate rain, snow, fog, and overcast palettes. Balanced and High draw a static seeded cloud field in the visible sky only. Performance uses Godot's procedural gradient with the same colors, and no custom cloud shader.

Snow has a cool drift layer over muted ground, and the dune palette pushes strong yellow toward neutral sand and scree. Balanced and High sample licensed color and normal maps only at useful viewing distances. Normal detail fades out earlier; Performance does not load either map. The climate branch reuses existing ground samplers, leaves terrain physics and saved weather alone, and runs before district roads and waterways.

## Surface sources

Both are redistributed under the publisher's [CC0 license](https://polyhaven.com/license). Runtime files are under `assets/textures/ground`. Original bytes were verified against the publisher's per-file size and digest.

| Source | Author | Runtime files |
| --- | --- | --- |
| [Snow 03](https://polyhaven.com/a/snow_03) | Rob Tuytel | `snow_03_diff_1k.jpg`, `snow_03_nor_gl_1k.jpg` (same bytes as Project Roman Pack 05) |
| [Sand 03](https://polyhaven.com/a/sand_03) | Charlotte Baglioni | `sand_03_diff_1k.jpg`, `sand_03_nor_gl_1k.jpg` (publisher download) |

## Reproduce

```powershell
& $Godot --headless --path . --script res://tests/climate_presentation_test.gd -- --weather=clear --hour=12
& $Godot --path . --resolution 1600x900 --script res://tests/climate_presentation_test.gd -- --weather=clear --hour=12 --climate-capture=noon
```

Repeat the rendered command with `--field-climate-off` and a different capture label for a same-seed baseline. Add `--quality=performance` after `--` to verify the inexpensive path. For Vulkan use `--rendering-method forward_plus --rendering-driver vulkan` before the separator. Captures write to the game's `user://` directory; use a disposable Godot data directory for standalone verification.

## Local verification

Godot 4.4.1 on RTX 3070 at 1600x900: temperate, desert and snow all passed rendered clear-noon checks in Compatibility Balanced (old and new), portable Compatibility Performance, and Vulkan Forward+ High. In the fixed-camera Compatibility comparison, 100% of the sampled near-snow patch was clipped to near-white before the change and 0% afterward. The test samples one deliberately selected foreground patch, not the whole frame. Neither new sky nor ground material modifies visibility, collision, or regional terrain generation.
