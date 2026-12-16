# Phase 2G | Campaign prototype

Run `res://scenes/main.tscn` with Godot 4.4.1. Choose USA, United Kingdom or France. New games and loads open paused. Play resumes the selected speed. Each second at 1x, 2x, 4x or 8x advances that many strategic minutes. Tactical physics remains independent of that multiplier.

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

Run `pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath <local-console-executable>`. The runner checks project resources, assets, paths, complexity, both scenes and 13 test suites. Use Godot with `--headless --path . --script res://tests/playback_benchmark.gd` for the optional wall clock probe. To inspect graphics use `--path . --script res://tests/interface_test.gd` and repeat with `-- large`. Images go under ignored `tools/reports/`.

Representative Windows measurements from this phase, Godot 4.4.1, single runs, no performance thresholds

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

## Next

Validate balance over extended campaigns and add connected supply routes before expanding the roster. Review the provisional campaign timer and background physics costs. Building occupancy currently exposes reservations and destruction state. Interior movement, window interaction and player garrison commands remain future work. See [asset handoff](docs/codex/ASSET_HANDOFF.md) and [known issues](docs/codex/KNOWN_ISSUES.md).
