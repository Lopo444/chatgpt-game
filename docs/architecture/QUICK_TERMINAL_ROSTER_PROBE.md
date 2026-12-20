# Quick Battle terminal-roster probe

The experimental `--quick-live-view-probe` flag requires
`--quick-active-admission`. A death or append invalidates a stable ordered
snapshot of living candidates. Only the neighborhood build, movement
dispatch and final per-tick sweep use it. The canonical roster remains
append-only for actor IDs, and the live snapshot is replaced rather than
mutated while a callback might be iterating it. Each downstream caller
still applies its existing deployment/life checks. Medical, transport,
objective state, reinforcement admission, and campaign behavior remain
unchanged. Normal games do not enable this flag.

A headless synthetic Quick Battle kept 24 living actors and 384 terminal
records through 270 fixed simulation steps. ABBA runs with the same seed
had identical final state fingerprints. Median tick time was 1.13-1.20 ms
without the flag and 0.94-1.01 ms with it. This is a narrow stress-test
trace, not rendered FPS or a general large-battle guarantee.

    godot --headless --path . --script res://tests/quick_live_churn_profile.gd -- --quick-active-admission
    godot --headless --path . --script res://tests/quick_live_churn_profile.gd -- --quick-active-admission --quick-live-view-probe

Run `tests/quick_live_candidates_test.gd` with both flag states to
check stable ordering, preservation of inactive-but-living actors,
and vanilla fallback for ordinary or campaign contexts.
