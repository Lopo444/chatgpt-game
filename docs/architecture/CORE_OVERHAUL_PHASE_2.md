# Core Overhaul Phase 2

This branch changes ordinary newly generated battles and launches the
normal menu. No new scenario is bundled.

- **Settlements v7:** Crossroads commons, paired hamlets, lane villages,
  and market blocks add new frontage and local connections. Main roads
  are kept; old maps are versioned. The same regional grass and single
  crop/soil pair remain in force.
- **Forest:** Shared close spruce and distant crowns use less repetitive
  silhouettes. Near meshes keep their original triangle count; far
  crowns are reduced from 574 to 542 triangles. The terrain generator
  keeps its old tree collision/cover contracts.
- **Sky:** Two directional layers distinguish cloud shape and underside
  across clear, fog, rain, snow and overcast. Performance still uses
  the simpler sky. No weather-detection or tactical visibility changes.

- **Animation CPU:** Skip unused inactive-unit view queries. In a controlled 300-operator headless run, the 220 inactive units saved about 0.27 ms per tick with matching actor and full-bone state. This does not measure rendered FPS.

**Launcher:** `Run MERIDIAN Core Overhaul Phase 2.cmd`. Existing menu and
campaign behavior, separate save profile, same Godot version. Pass
`--record` to the launcher to collect 240 continuously focused frame
intervals per overhead or direct mode in ordinary battles. Reports stay
in the Phase 2 profile under `regular_battle_frame_times`. Partial reports
need at least 120 samples. The recorder does not alter the scene and is
disabled in headless runs. Reports measure frame pacing, not GPU time.

Headless integration covers real generated maps, terrain replay, campaign
handoff, tree placement and sky/visibility behavior. Whether the new art
looks better at eye level, and rendered frame pacing, still require the
visible regular game.