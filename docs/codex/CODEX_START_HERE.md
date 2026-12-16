# Codex Start Here

1. Run `pwsh -NoProfile -File tools/run_foundation_checks.ps1` before editing. Use Godot 4.4.1 via -GodotPath, GODOT_PATH or PATH. Logs and grid benchmarks are in tools/reports/. Generate the tracked repository snapshot only on explicit request.
2. Read `project_manifest.json`, `docs/architecture/SYSTEM_MAP.md`, and only the subsystem files named by the task.
3. Keep `res://scenes/tactical/rts_demo.tscn` as the single canonical tactical demo. Do not create another demo unless explicitly requested.
4. Do not create final military unit meshes. Unit visual assets are externally managed; gameplay code should load scene paths from data.
5. Preserve deterministic seeds and data contracts. Never silently change save or battle schema versions.
6. After editing, rerun validation and report: files changed, tests run, failures, performance risk, migration impact.

## Task response format
- Goal
- Relevant files only
- Assumptions
- Implementation
- Validation evidence
- Known risks
- Smallest next task
