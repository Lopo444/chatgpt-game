# Core Overhaul branch

This branch changes ordinary new Quick Battles and Campaign battles. It is
not a scripted mission or an asset-review scene.

- New battles generate v6 terrain with regional seeded ridges and drainage
  forms. The same mesh underlies rendering, collision and navigation.
  Existing road, crop and town layout identities remain coherent.
  Saved v0–v5 worlds retain their original generation path.
- Regional lighting uses weather-aware key light, ambient fill and a
  broader highlight response without new lights or effects. Performance
  retains its earlier lighting path. Existing visibility checks are
  unchanged.
- Close corn and sunflower models use rebuilt blade shapes and continuous
  shading with fewer triangles. Their distant meshes, wheat, seasons,
  crop placement and maps remain unchanged.
- The shared fieldstone model uses layered erosion ledges instead of a uniform bulge. Its texture, 638 triangles, bounds, cover and collider settings are unchanged.
- Detailed infantry preserve stride phase across compatible gait changes
  and cap time advance when returning to view after a visibility change.
  Existing simulation and lighter fallback visuals remain independent.

Run the project's standard Godot entry point to use these changes. The
Windows Core Overhaul launcher opens the normal menu with separate
local save data and the previously tested character/RTS presentation
options. It requires no new scenario. Keep existing project/launcher
copies untouched. Private models are local optional installations, not
part of the branch. GPU cost and visual signoff require a rendered run.