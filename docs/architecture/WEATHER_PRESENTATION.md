# Tactical weather presentation pilot

The existing tactical weather chooses where and when it rains. On rainy
fields, a single quiet ambience bed plays in both RTS and first person.
The rain emitter uses a tapered texture on its existing particles; it
does not add falling particles or a new weather state. Rain already
hides at high camera elevations. Near the ground, short animated splashes
land on exposed terrain within the current view. The effect reuses at most
16 sprites, skips covered ground, and is disabled on the Performance preset.
Returning to Earth, switching active battles, or closing the scene stops
its local weather presentation. A short cue confirms
explicit switches between tactical command and direct control. Both sounds
use the existing Master volume and mute settings.

## Test in Godot 4.4.1

Run the tactical scene with explicit conditions:

```text
godot --path . res://scenes/tactical/rts_demo.tscn -- --sector=small --weather=rain --hour=12
```

Use the rendered check to cover RTS and first person with a fixed scene.
Repeat with `--weather-pilot-off` for the original rain draw pass and no
new audio, and with `--weather=clear` for the dry control. Use `--rain-splashes-off`
to compare just the ground effect. Optionally add
`--weather-pilot-capture` to save images in Godot's user-data folder.

```text
godot --path . --script tests/weather_presentation_test.gd -- --weather=rain --hour=12
```

## Runtime asset credits

- `sfx_rain_bed_v01.ogg`: derived from Caesar's [Rain and thunder](https://commons.wikimedia.org/wiki/File:Rain_and_thunder.ogg), released into the public domain. Trimmed to 9.75–16.25 seconds, with a 0.70-second crossfade and level adjustment, then encoded as a 5.80-second Ogg Vorbis loop.
- `sfx_control_switch_v01.wav`: unmodified `confirmation_001.wav` from [Kenney Interface Sounds](https://kenney.nl/assets/interface-sounds), CC0 1.0.
- `tex_rain_streak_v01.png`: original MERIDIAN weather mask from the Project Augustus VFX batch. The intake keeps the source generator and the rest of the batch.
- `tex_rain_splash_v01.png`: original 4-by-4 MERIDIAN rain splash atlas from the same VFX batch.
