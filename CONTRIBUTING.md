# Development Workflow

This repository is designed for two contributors and AI coding agents.

## Task contract

Before editing, define:

- Objective: one concrete outcome.
- Relevant files: only files needed for the objective.
- Preservation: existing behavior that must remain unchanged.
- Validation: commands or checks that prove the change.
- Documentation: only directly affected documentation.
- Completion report: files changed, validation, risks, and next task.

Read [AI_INSTRUCTIONS.md](AI_INSTRUCTIONS.md) first. Read
[ARCHITECTURE.md](ARCHITECTURE.md) before architecture changes. Read
[DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md) for current scope.

Do not perform repository-wide searches unless the task requires them.

## Git strategy

- Keep `main` runnable and releasable.
- Start each task from the latest `main`.
- Use short-lived branches:
  - `feature/<objective>` for code
  - `asset/<objective>` for art
  - `fix/<objective>` for defects
  - `docs/<objective>` for documentation
- Keep one branch focused on one objective.
- Rebase only local feature commits. Do not rewrite a shared branch.
- Open a pull request for every change. One contributor reviews the other.
- Do not self-merge when the other contributor is available.
- Merge only after required validation passes.
- Delete a branch after it is merged.

## Pull requests and reviews

Use [.github/pull_request_template.md](.github/pull_request_template.md).

The reviewer checks:

- The change matches the stated objective.
- Existing behavior is preserved.
- Architecture rules are not bypassed.
- Validation is relevant and reproducible.
- Documentation reflects actual behavior.
- No generated files, secrets, or unrelated edits are included.

Resolve review comments in the branch, then re-run affected validation.

## Asset integration

Follow [ASSET_WORKFLOW.md](ASSET_WORKFLOW.md).

- One contributor owns each asset or scene being edited.
- Integrate source `.blend` files and exported `.glb` files in the same PR.
- Avoid simultaneous edits to the same `.tscn`, `.blend`, or `.glb`.
- Pull the latest `main` before starting an asset task.
- Do not overwrite another contributor's binary file; coordinate and merge
  their branch first.
- Do not enable Git LFS automatically. If large binaries require it, both
  contributors must agree and verify GitHub storage/quota limits first.

## Conflict prevention

- Keep changes small and merge frequently.
- Prefer separate scenes and scripts over editing a shared scene.
- Never use destructive Git commands or rewrite unrelated work.
- If a binary or scene conflict occurs, stop and ask the other contributor
  which version is authoritative.
- Preserve unrelated changes in the worktree.

## Commit messages

Use:

```text
type(scope): concise summary
```

Examples:

```text
feat(core): add deterministic command queue
fix(save): reject malformed state data
asset(infantry): add rifleman source and export
docs(workflow): define branch conventions
test(core): cover pause behavior
```

Keep the subject under 72 characters. Explain non-obvious rationale in the
body. Never commit credentials or local environment files.

## Godot UID policy

Track source-script `.gd.uid` files alongside their `.gd` sources for Godot
4.4. Do not commit `.godot/`, imported resources, or editor caches. If a UID
file is regenerated, include it in the same focused change as its source.

## Lightweight validation

Run the smallest relevant checks:

| Change | Validation |
| --- | --- |
| Documentation only | `git diff --check` |
| GDScript or project config | Godot editor initialization |
| Core/UI behavior | Core framework test and main scene |
| Scene or asset | Editor scan, main scene, and changed scene |
| Save/load | Core test plus manual slot round-trip |
| Performance-sensitive code | Editor profiler against a recorded baseline |

Commands:

```bash
git diff --check
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/core_framework_test.gd
godot --headless --path . --quit
```

For broken resource references, open the changed scene in the editor and run
the main scene. For performance changes, compare the same scenario on the same
machine before and after; investigate a meaningful frame-time regression.

Do not add CI or paid tooling unless repeated local failures justify it.
