# Phase 2L | Strategic operations

Phase 2L adds a command tree, funded international movement, real contacts, sector entry and hourly national reviews. See docs/architecture/STRATEGIC_OPERATIONS.md for controls, save compatibility, verification and measurements.

Phase 2K keeps the canonical tactical scene and format 8. See docs/architecture/TACTICAL_SCALE.md for simulation cadence, squad planning, profiling, measured limits and the local benchmark commands.

Phase 2J adds transport, finite field supply, repairs, terrain routing and eye control. See docs/architecture/MECHANIZED_OPERATIONS.md for controls, compatibility and test results. Older phase entries below are historical.

Phase 2I adds squad orders, finite weapons, direct soldier control and inventory-backed light armor. See docs/architecture/FIELD_CONTROL.md for controls, limits and benchmark reproduction.

Run `res://scenes/main.tscn` with Godot 4.4.1. Choose USA, United Kingdom or France. New games and loads open paused. Play resumes the selected speed. Each second at 1x, 2x, 4x or 8x advances that many strategic minutes. Tactical physics remains independent of that multiplier.

The tactical [weather presentation pilot](docs/architecture/WEATHER_PRESENTATION.md) adds a rain ambience loop, a textured rain draw pass and a direct-control transition cue.

The tactical [lighting pass](docs/architecture/TACTICAL_LIGHTING.md) adds low-sun shafts in Balanced and screen-space bounced lighting with volumetric shafts in optional Forward+ High.

The tactical [material and creek pass](docs/architecture/TACTICAL_MATERIALS_AND_WATER.md) adds portable road and cottage scans, independent optional material families and animated water with presentation-only bank transitions.

New procedural fields use [district layout v5](docs/architecture/PROCEDURAL_DISTRICTS.md) for varied seeded networks, clustered settlements, larger parcels with one crop per battle, and shared regional grass around homes. Existing battle layouts retain their saved version.

The [campaign handoff playtest](docs/architecture/CAMPAIGN_HANDOFF_PLAYTEST.md) verifies a fresh battle from entry to withdrawal, including squad order continuity, clear control hints, and pause that belongs to the active view.

The [RTS command dock](docs/architecture/RTS_COMMAND_DOCK.md) groups unit status, quick squad selection and orders at the screen edges, with collapsible reinforcement controls.

The [larger-sector handoff probe](docs/architecture/SECTOR_HANDOFF_SCALE.md) covers live 72-, 150- and 300-unit opening deployments and measures the RTS-to-first-person transition.

The [tactical climate pass](docs/architecture/TACTICAL_CLIMATE_PRESENTATION.md) differentiates snow, sand and skies by biome and weather, with a lightweight Performance path.

The main menu's **Play first battle** opens [Orchard Crossing](docs/architecture/FIRST_PLAYABLE_BATTLE.md), a seeded RTS-to-first-person scenario with a campaign debrief.

The default window size is 1920 × 1080. A matching 1080p display uses a borderless window so the title bar does not reduce the game area. Saved display settings still take precedence, and UI scaling is unchanged.

See [large-battle frame pacing](docs/architecture/LARGE_BATTLE_FRAME_PACING.md) for the 150- and 300-unit live 1080p profile and movement/presentation checks.

Procedural boulders use the authored [weathered fieldstone](docs/architecture/WEATHERED_FIELDSTONE.md), with the same placement, collision, and cover rules.

Large generated villages use an authored [plaster farmhouse](docs/architecture/PLASTER_FARMHOUSE.md) on farm lots and a [timber barn](docs/architecture/TIMBER_BARN.md) on barn lots. Other building kits and gameplay keep their existing generation paths.

## Earth and field controls

The layer selector keeps the same latitude, longitude, zoom and selection. Hybrid combines NASA Blue Marble and Natural Earth. Political emphasizes sovereignty. Terrain suppresses border lines. Provinces and Control show boundaries above 18 pixels per degree. Roads shows route-grid roads and rivers above 64 pixels per degree. Economy counts plants by reporting region and Supply displays formation stock bars. World resets the camera. Country toggles the national report.

Press E for the economy, M for forces, Space for pause and Escape to close the active drawer. The economic table converts stored thousandths to units and displays hourly net changes and shortages. Click a configured country to change the controlled economy. Other countries are inspection only.

Standalone tactical play starts paused. Queue a soldier, squad or vehicle order in the right panel and press Space. Costs and delays are in data/tactical/purchases.json. In campaigns, use the support selector to dispatch an eligible deployed group through GameManager. Use B with selected infantry and right-click a marked building to request entry. X exits. Use the minimap to pan, drag to select, right-click to order, G to toggle attack move and H for stance.

## Play a campaign

- Earth offers global navigation, Admin-1 inspection and regional markers. The regional index contains 4,596 features. The campaign economy covers three countries.
- Open Forces to raise a line or mobile group. Select on Earth, click home territory to deploy and right-click a destination to move. Intercept after a minute of movement or at contact. Battles supports manual control, delegation, switching, reinforcement, withdrawal and history. Each live battle hosts the canonical `res://scenes/tactical/rts_demo.tscn`.
- Split, merge and disband idle reserves. A template sets authorized strength. Survivors and equipment go back to national stock on disbandment. Enable replacements for hourly delivery at home. Active participants, inbound support and moving groups are locked.
- Recruit from finite eligibility, then train completed recruits. Order equipment against materials, energy, components and cash. A single prepaid queue holds 12 jobs per country. Manufacturing scales with staffed industrial capacity up to nominal speed. Open Economy for stock, output, prices, employment, government funds, defense spending and construction.
- Idle groups incur hourly maintenance. Fuel and components replenish aggregate supply. Home roads improve throughput. Replacements consume fuel, funds and reserves. Combat and travel draw down supply. No separate ammunition ledger, physical depots, connected supply routes or international trade yet. Eligible pools are scenario allowances, independent of civilian employment.
- Settings stores fullscreen, mute and initial speed locally. Continue loads the most recent valid slot by timestamp.

## State and scheduling

`GameState` owns formations, national depots, economies, campaign control, engagements and outcomes. `GameManager.save_game` refreshes live fields and clock debt. Format 8 includes speed, pending fractional and overdue minutes, serials, funded work, replacement flags and field structure changes. Older formats through 7 seed national stocks and default to 1x. Existing fields retain their earlier procedural layout. Keep a backup before overwriting old saves.

The clock processes at most 64 minutes per update and carries remaining debt. Each minute advances movement, arrivals, economic schedules, mobilization and contacts. Economic transactions copy and validate on event boundaries. See `src/military/mobilization.gd`, `data/mobilization.json` and `data/formation_templates.json`.

## Local verification

Run `pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath <local-console-executable>`. The runner checks project resources, assets, paths, complexity, both scenes and 14 test suites. Use Godot with `--headless --path . --script res://tests/playback_benchmark.gd` for the optional wall clock probe. To inspect graphics use `--path . --script res://tests/interface_test.gd` and repeat with `-- large`. Images go under ignored `tools/reports/`.

Phase 2G baseline measurements, Godot 4.4.1, single runs, no performance thresholds

| Scenario | Measurement |
| --- | --- |
| Paused through 8x over 2.104 to 2.105 seconds per speed | 0, 2, 4, 8, 16 completed minutes plus fractional carry |
| Synthetic 8x day with production, training and deliveries | 39 to 46 ms CPU-side elapsed vs 927 ms before skipping copies between events |
| 100 raise, split, merge and disband cycles | 2.3 to 3.0 ms |
| Strategic save and reload combined | 15 to 17 ms |
| Two concurrent fields | 16.4 MB Godot static memory delta, 20 focus switches in 1.26 ms |
| Two-field save, restore and withdrawal | 11.5 ms, 144 ms and 0.85 ms |
| 90 delegated physics frames | 1.35 s wall time including engine pacing |
| 200 Forces text refreshes | 2.3 ms excluding rendering |

Rendered and inspected six views at 1920x1080 and 2560x1440 on RTX 3070 using OpenGL compatibility. Other aspect ratios and operating systems remain unverified.

## Phase 2H verification

Local RTX 3070, Godot 4.4.1 compatibility renderer, NVIDIA 616.56. Representative samples from the development machine. These measure engine frame intervals with vsync disabled, not guaranteed frame rates.

| Probe | Result |
| --- | --- |
| Earth pan and zoom, 100 frames at default window | Median 0.67 ms, p95 6.62 ms, 85.1 MB texture memory reported |
| Paused tactical scene and HUD at 1080p | Median 1.02 ms, p95 2.18 ms |
| Paused tactical scene and HUD at 1440p | Median 1.30 ms, p95 2.90 ms |
| Select all and update HUD 100 times, large field | 13.8 ms headless |
| Nearby building order | 108 microseconds, 19 physics frames to enter |
| Two campaign fields, headless | About 17.3 MB static memory delta, 90 background physics frames in 1.36 seconds including engine pacing |
| Two live fields at 1440p | 20 focus switches in 1.42 ms, save 14 ms, restore 189 ms |

Run the graphical interface_test, field_render and concurrent_test scripts with the same window arguments above. Allow concurrent_test to run to completion. field_render supports an optional diagnose argument to compare shadow and lighting settings. tests/field_play_test.gd checks delayed purchases, selection, terrain picking, large-map orders, building approach, exit and collapse, and play beyond 180 seconds. Concurrent coverage includes seated campaign save and reload.

## Remaining work

Test longer campaigns and higher concurrency before setting a supported battle count. Each hidden field still runs isolated physics. The current timing probe crosses 180 seconds by setting elapsed time directly. No hours-long soak or RTX 4070 validation was performed. Occupants use discrete positions with abstract exposure. Building interiors, detailed firing arcs, individual possession, full equipment categories and independent campaign purchases remain future work. See [asset handoff](docs/codex/ASSET_HANDOFF.md) and [known issues](docs/codex/KNOWN_ISSUES.md).
