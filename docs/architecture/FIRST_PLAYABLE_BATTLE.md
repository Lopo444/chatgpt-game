# Orchard Crossing

Choose **Play first battle** on the title screen. It starts a new USA campaign in memory, without reading, overwriting or creating a player save. The existing save menu works normally if the player chooses a slot. The battle starts paused with the field briefing. Dismiss it and press Space. Drag to select and right-click to move, then use V to take over the selected infantry unit. V returns to the previous command view and selection. Use the existing compact support drawer to request the co-located reserve and choose an available entry sector. The field offers a confirmation before ordering physical withdrawal.

The opening uses procedural sector seed 78 and the normal terrain, regional material, roster and save pipelines. Hold BRAVO when the ten-minute simulation clock expires; blue or red ownership wins, and neutral is a draw. Normal elimination and withdrawal can end the battle earlier. The countdown pauses with the field; the time limit does not interrupt an in-progress retreat. This rule is scoped to the optional scenario ID in the battle record. The engagement seed still records campaign time, while the scenario's layout seed is separate. Save format 8 is unchanged.

The foreground scenario opening's settlement pauses the campaign and shows the debrief on Earth, with personnel and equipment losses by formation. Current campaign state remains authoritative. Open the same read-only report later from **Battles > Debrief**. Opening a report never runs settlement. Old history without an equipment dictionary reports no recorded equipment losses. Normal campaign battles never auto-open the debrief.

First-person steps are synthesized local foley, using one non-spatial emitter. Horizontal distance drives playback, with two cues each for grass, exposed soil and hard ground. Surface selection reuses the rendered district and existing hard-surface query. Pausing, leaving direct control or hiding the field stops the emitter. No remote download, third-party assets, or per-unit audio loop is needed.

## Verify

```text
godot --headless --path . --script res://tests/first_battle_test.gd
godot --path . --resolution 1920x1080 --script res://tests/first_battle_test.gd
godot --path . --resolution 1920x1080 --script res://tests/sector_handoff_benchmark.gd -- --units=300 --seconds=10 --render-probe
```

The scenario test uses scratch saves, the real title-screen button, the campaign field and its squads, the clock, and ordinary withdrawal. It checks dually controlled movement, local step emission, reserve dispatch, objective capture, timer victory, persistent losses, and exact-once settlement after reload. It drives the timing boundary near expiry rather than waiting ten real minutes. Set MERIDIAN_CAPTURES for graphical screenshots. The optional sector probe reports live frame intervals, script-side physics and animation timing, draw calls and renderer timing where available. Do not infer GPU capacity if the selected renderer returns a zero timer. Rendered campaign tests can emit the previously documented Compatibility texture warnings at shutdown; the assertions and headless tests are separate from those warnings.

## 300-unit scale check

Two 10-second samples per view on the RTX 3070 at 1080p in Compatibility, using a separate synthetic 300-unit sector (not Orchard Crossing's opening roster). These instrumented runs use the same seed, renderer and movement in the existing probe.

| View | Median frame | p95 frame | Avg. script physics per step | Median render GPU | Median draws |
| --- | ---: | ---: | ---: | ---: | ---: |
| Opening RTS | 22.0–22.1 ms | 35.1–36.5 ms | 10.5–10.6 ms | 4.7–4.8 ms | 2,230–2,233 |
| Moving first person | 35.7–43.7 ms | 50.0–52.8 ms | 12.1–12.3 ms | 7.3–7.8 ms | 2,468–2,485 |

Physics steps and GPU timers do not sum to frame interval. Both costs rise in first person, so the measurements do not establish a single bottleneck. A matched follow-up can isolate close-up rendering from pathing and actor updates; this milestone does not lower visual quality or claim a frame-rate improvement.
