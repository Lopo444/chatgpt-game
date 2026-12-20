# MERIDIAN core gameplay overhaul

This tranche changes the normal game, not a scripted scenario. Existing campaign save formats and Godot 4.4.1 remain supported; fresh battles use versioned street frontage while old layouts retain their original seed behavior.

## Design references

- [Men of War: Assault Squad 2, official trailer](https://www.youtube.com/watch?v=sqybvSKz550&t=34s): silhouettes and prominent terrain contact effects read at overview scale; keep the battlefield freer of persistent overlays.
- [Call to Arms, official RTS footage](https://www.youtube.com/watch?v=z__WIZ0_AY8&t=28s) and [direct-control footage](https://www.youtube.com/watch?v=dqWHxadeO14&t=24s): keep participant identification legible in RTS, use an equipment/action strip in direct control, and keep the central view largely open.
- [Gates of Hell, developer infantry-control chapter](https://www.youtube.com/watch?v=o7-Rc0_LSQk&t=120s): camera mode and soldier identity should feel like the same live battle. The visible reference UI is not required to be reproduced.

Gemini reviewed the on-screen hierarchy. Its useful suggestion was to put the timed action near the reticle only when active, with the authoritative equipment state staying in its own compact panel. DeepSeek reviewed ownership and order transitions: keep failed units on prior assignments, prove partial confirmations from the authoritative path, use fresh input edges across mode changes. Suggestions are design input; the Godot tests determine acceptance.

No source, assets, archive contents, source screenshots or configuration were copied from installed reference games or sent to either service. The title directories and shipping media were checked read-only. All production changes are in MERIDIAN systems or original/project-bundled content.

## Verification boundaries

Headless Godot checks prove movement, collision, state ownership and replay invariants. They do not establish native frame rate or final graphic appearance. The existing native 1080p frame telemetry is available via the launcher's `--record` option. No default branch merge, engine update or normal save edits are part of this release.
