# Meridian asset proving ground v1

Use this separate Godot script to put a generated art upgrade in the same
regional terrain, material, sky and daytime lighting it uses in Meridian.
No battle, AI, selection, weapons, combat, HUD or saves are created. It does
use the normal generator, whose diagnostic report writes to user data; use an
isolated APPDATA on Windows. The script forces portable regional content
within its own process and does not modify settings or scenes.

The three v1 settings use the minimum existing production preset that contains
all supported architecture paths (a local field, ~1 km across). Only one field
exists at a time. The review camera examines one accepted lot; the rest remains
real backdrop, not a blank plane. Defaults are clear weather at 13:00 using the
actual production landscape configuration. Use --weather=overcast to compare
the same camera at a lower-contrast lighting state, and --hour=16 to check sun
direction. The stage logs its seed, placement, world lighting and renderer.

| Profile | Source |
| --- | --- |
| workshop | 86277, urban fixture metadata, TownServiceWorksVisual |
| shed | 81214, temperate, ImplementShedExterior |
| cottage | 442217, temperate, accepted modular cottage |

Each target uses the same fixed 57-degree FOV for a 1.67 m above-grade eye
view and the overhead tactical view. By default the scale soldier uses the
installed detailed infantry visual selected for a rifle squad in the base
game, with only its skinned body visible. The built-in standing idle is sampled
once, not simulated. The detailed model is uniformly sized from its visual
bounds to 1.80 m and anchored at sampled ground height. It is not the tactical
2.2 m collision capsule.

The installed detailed asset stays local; its output files are marked
_detailed_user_only. Do not send those images or source files to external
services or publish them unless their terms are independently cleared. Use
--no-scale-figure for paired external reviews: no soldier asset is loaded or
placed, framing is unchanged, and filenames end _environment_only. Use
--portable-scale for the standalone, original unarmed figure in an external
art review; it does not load the local detailed operator and marks output
_portable. A missing or incompatible detailed variant falls back to that same
portable figure and prints a fallback notice.

From an isolated Windows user-data session:

    godot --headless --path . --script res://tools/asset_proving_ground.gd -- --asset-proving-ground-v1
    godot --headless --path . --script res://tools/asset_proving_ground.gd -- --asset-proving-ground-v1 --asset=workshop --weather=overcast

Select a future accepted art node already emitted by the generator with
--asset=workshop --landmark-name=ExactMeshChildName (or choose the regional
profile that generates that object). A missing name/asset shows an explicitly
labeled accepted regional fallback, not silently a successful target. Add a
production-style seed to PRESETS for assets that occur in another region.
Neither the mannequin nor arbitrary model files outside this project are
needed for the scene to generate.

## Full-color 1080p capture

The headless command checks geometry, preview camera placement and environment
settings but has no GPU pixels. For a manual capture from a separate
*graphical review isolate* (never add this to the normal project), ensure
display/window/size/no_focus=true in the isolated startup config, verify the
window is confined to an intended display/session before launch, and preserve
the same graphics preset. The script refuses capture under headless or if the
no-focus startup setting is absent. That check does not itself prevent focus
when a graphical process is started incorrectly. Do not run on the active
desktop just to obtain screenshots. When safe:

    godot --path . --script res://tools/asset_proving_ground.gd -- --asset-proving-ground-v1 --asset=workshop --capture

The 1920×1080 eye and RTS frames are saved under that isolate's user data,
using the engine SubViewport and appropriate _detailed_user_only, _environment_only or _portable
suffix. The full paths are logged. Graphical
readback and visual quality are not claimed by the headless test.

### Guarded Windows launcher

`tools/run_asset_proving_ground_windows.ps1` defaults to headless checks. Provide
the installed Godot executable and a new output directory outside the game
checkout. For example, from this project:

    .\tools\run_asset_proving_ground_windows.ps1 -GodotExe "C:\path\to\Godot.exe" -OutputDirectory "D:\MeridianReviews" -Assets workshop,shed -Weather clear,overcast

For genuine frames add `-Capture` only on an authorized Windows setup with a
secondary display to the right. The launcher creates an isolated startup
profile and separate user-data/profile per asset and weather, makes the small
review window non-focusable, checks the physical display location, and aborts
its own capture if the foreground changes. Its 96×72 startup window does not
change the 1920×1080 SubViewport results. The isolate links project resources
and the imported resource cache without editing the main project settings.
The renderer and existing textures remain the project's own. Add
`-EnvironmentOnly` for external paired neutral/engine-lit reviews; no local
soldier is loaded, and files are marked `_environment_only`.

Manually verified on Godot 4.4.1 Compatibility: all three assets in clear and
overcast produced real 1080p pixels on an allowed right-side monitor with the
foreground unchanged. The localized detailed standing operator was also
verified in all three clear views, licensed-user-only, not mandatory in a
public portable installation. This is visual QA, not a frame-rate benchmark.

### Bugs found by the first production-lighting review

- Town workshop: the reachable urban view exposed a sky slit below the service
  eave. Both fascia returns now close it; the matching native camera shows
  a continuous dark soffit, not sky. Placement, collider, texture and draw
  surface count are unchanged.
- Timber shed: the wood-only material lift preserves readable plank/door
  shapes from the shaded side. The same atlas sample and surface are used;
  metal, sill, stone, exposure and renderer settings are unchanged.
- Ordinary meadow: the existing near grass photo contributes bounded luminance
  texture without replacing the region's base hue. At the matched shed camera
  the sampled near brown grass became green; distant control grass values
  matched byte-for-byte. Crops, climate surfaces and road/water are unchanged.
- Building access paths: a spare off-road atlas channel marks the existing
  path footprint. Filtering feathers temperate, non-snowy edges into the
  same meadow with a warmer worn center. Clear and overcast native review
  retained the original route and grass away from the verge. The shader
  reuses the atlas fetch and the existing close-range material sample.
- Interior prototype: the walk-in, nearest reachable slot and right-click
  diagnostics are not a live building feature and do not alter normal saves,
  possession, garrison or unit orders.

See [Kitchen proving ground](KITCHEN_PROVING_GROUND.md) for the optional California campaign eye and cutaway preset.
