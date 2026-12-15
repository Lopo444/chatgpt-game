# Validation Checklist

- Godot headless editor exits without `Parse Error` or `SCRIPT ERROR`.
- No mixed indentation in `.gd` files.
- No legacy `mega_*` references in active code.
- All `res://` paths resolve.
- JSON files parse and required schemas/examples exist.
- `rts_demo.tscn` loads and F6 smoke test passes.
- Movement, selection, combat, objectives, reinforcements, pause and restart regressions checked.
- Medium map generation under provisional 2-second target; Large under 5 seconds; Huge under 12 seconds.
- Report node count and peak unit count for performance-sensitive changes.
