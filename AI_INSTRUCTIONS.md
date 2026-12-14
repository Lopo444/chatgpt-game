# AI Instructions

## Start here

Read [ARCHITECTURE.md](ARCHITECTURE.md) and
[DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md). Read
[GAME_SYSTEMS.md](GAME_SYSTEMS.md) only when changing a system interface.
Read [GAME_VISION.md](GAME_VISION.md) only when scope is ambiguous.

Use [CONTRIBUTING.md](CONTRIBUTING.md) for task, Git, review, and validation
workflow. Use [ASSET_WORKFLOW.md](ASSET_WORKFLOW.md) for art changes.

## Task contract

Before editing, identify:

- One concrete objective.
- Relevant files and interfaces.
- Existing behavior to preserve.
- Validation to run.
- Documentation that actually changes.

Do not search the repository widely unless the task requires it.

## Repository rules

- Preserve the single authoritative game state.
- Separate simulation logic from UI and rendering.
- Keep module boundaries explicit.
- Prefer GDScript and built-in Godot APIs.
- Do not add paid services or unnecessary dependencies.
- Do not implement unrequested systems.
- Keep scripts small and focused.
- Use data-driven definitions for gameplay data.
- Update directly related documentation.
- Do not change existing interfaces without a documented reason and test.
- Do not create duplicate state managers or global singletons.
- Do not hardcode equipment statistics in scripts.
- Do not add per-frame simulation work without a measured need.

## Coding workflow

1. Inspect Git state and only the relevant files.
2. Make the smallest complete change.
3. Reuse existing helpers and conventions.
4. Run the smallest relevant validation.
5. Update directly affected documentation.
6. Report files changed, validation, remaining risks, and next task.

Do not reset or discard unrelated work. Do not rewrite documentation unless
behavior or architecture actually changed.

## Naming and style

- Files and directories: `snake_case`.
- Classes and resource types: `PascalCase`.
- Variables, functions, and signals: `snake_case`.
- Constants: `UPPER_SNAKE_CASE`.
- Enums: `PascalCase` type, `UPPER_SNAKE_CASE` values.
- Use static typing where practical.
- Use `@onready` only for direct child or known scene dependencies.
- Avoid broad catches, silent failures, and success-shaped fallbacks.

## Module interfaces

Subsystems expose explicit commands and read-only queries. A subsystem must not
directly mutate another subsystem's internal state. Cross-module events should
be typed and documented.

## Validation

Use the validation matrix in [CONTRIBUTING.md](CONTRIBUTING.md). At minimum,
run `git diff --check`. Run Godot editor initialization and the main scene for
project or GDScript changes. Run the core test for core/UI changes.

If Godot is unavailable, report that as a setup issue.
