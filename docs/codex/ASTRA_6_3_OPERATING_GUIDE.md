# Astra 6.3 Operating Guide

Use this repository as a constrained engineering environment, not a blank-code prompt.

## Before work
1. Run `tools/run_foundation_checks.ps1`.
2. Generate a task packet with `tools/tools/build_codex_context.ps1 -Task <name> -Include <exact relevant files>`.
3. Read the packet, not the whole repository.
4. Check `project_manifest.json` for canonical ownership.

## During work
- Change the smallest coherent subsystem.
- Prefer data definitions over branches in controllers.
- Preserve the single canonical tactical scene.
- Add typed return values for Dictionary/Variant boundaries.
- Never use broad text replacement on GDScript without headless validation.
- New Blender assets must satisfy the asset manifest and asset standards.
- Final military models remain external; integrate through `model_scene` and sockets.

## After work
- Run Godot headless validation.
- Run `tools/run_foundation_checks.ps1` for asset, path, complexity, scene and test checks. New *_test.gd scripts must exit 0 and print a line ending in `tests passed.` on success.
- Update CURRENT_STATE, KNOWN_ISSUES, SYSTEM_MAP, and the manifest if architecture changed.
- Report exact files, commands, results, unresolved risks and rollback.

## Token control
- Do not paste generated binaries, import caches, or full unrelated scripts.
- Use targeted line ranges and generated context packets.
- For a bug, include first root error only; downstream preload failures are not separate causes.
