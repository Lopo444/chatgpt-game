# Native roster and reinforcement benchmark

Run Windows Godot 4.4.1 with local detailed infantry assets available.
Native mode refuses to publish a result when a soldier uses fallback
animation or the first-person arm assets cannot be loaded.

    .\tools\run_goal_native_roster.ps1 -GodotPath '<4.4.1-console-exe>' -StartNative -Roster 160,240,300 -Seeds 442217,620193 -Seconds 8 -Repeats 1 -Scenario Both

Use a free display and keep the game focused. The runner creates separate
userdata for every case and writes reports in the Git-ignored
`tools/reports/` folder. It fixes resolution and sampling controls,
records terrain art and renderer identity, and captures each view after
its timing interval. Native metrics include matching simulation tick
counts, p50/p95/p99 and fixed one-second windows at or above 30 FPS.
An opening case and a reinforcement-churn case must each pass in both RTS
and first person, on both seeds, before a roster is recommended. Review
captures for quality before comparing results to other configurations.

Replace `-StartNative` with `-DryWorkload` to check deployment,
camera/selection handoff and reinforcement work without a visible window.
A headless pass can never assert 30 FPS. Verified headless: 72-unit
opening/churn and both 240-unit seeds, with comparable 480 ticks each
view. The local detailed 72-unit churn case also verified 60/60 detailed
infantry and actual first-person art availability. No gameplay cap or
regular save behavior changes.
