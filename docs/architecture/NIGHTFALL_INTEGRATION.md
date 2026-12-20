# Nightfall integration checkpoint

This is the normal MERIDIAN menu and ordinary battles, not a scripted scenario. Existing saves can remain in their previous profiles. The release starts with the Squad Flow branch’s earlier current game features.

- The terrain minimap keeps a small cached public-land layer and static road batches, then draws intelligence, building status, selection, objectives, and camera live. At 720p and 1080p the same world position projects through the original map coordinate transform. The ordinary campaign and Quick Battle share this HUD.
- Moving formations leave muted environmental wakes appropriate to dry ground, wet surfaces, snow and pavement. The pool, distance limits and quality cap remain bounded. This pass changes presentation, not gameplay outcomes.
- Detailed operators keep the support boot planted through a turn and finish the swing through FPS → RTS handoff. Portable fallback is unchanged.
- Certified single-file admission is a reusable, tested passage component. Standard generated fields do **not** automatically opt in because a safe passage and holding zones have not been authored or certified there. Existing normal movement keeps its earlier opposed-traffic improvements.
- The existing `--record` launcher option separates RTS and direct frame intervals, clears incomplete samples if viewport size changes, and adds available Godot physics-tick and rendering-work counters. These counters may update at different rates and are not GPU frame timings. See [Godot’s monitor definitions](https://docs.godotengine.org/en/4.4/classes/class_performance.html).

## Review and validation

Gemini and DeepSeek both reviewed the visual/readability constraints and supplied follow-up questions to test the other perspective. Astra 6.3 Ultra reviewed minimap ownership and invalidation through the local Codex CLI; game tests were run separately. See the adjacent architecture notes for exact decisions, references and fixture limitations.

Headless coverage includes map hide/reveal, 720p and 1080p projection, fog and damaged buildings; clear/rain/snow wakes from actual movement; four opposed infantry through one certified opening, with physical occupancy checked; and detailed turn support/stance/camera handoff. Native billboard appearance, native minimap raster/timing, and full 1080p FPS remain unmeasured.
