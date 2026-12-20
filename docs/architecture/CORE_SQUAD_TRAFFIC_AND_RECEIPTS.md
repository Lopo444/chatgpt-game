# Squad traffic and order-state presentation

This pass applies to normal, non-possessed friendly infantry. It no longer decides who should slow down by comparing unrelated waypoint indices. Units spacing behind another unit use its actual location and heading. Head-on traffic checks the real body-height geometry near contact and briefly holds a passing side where there is enough room. A stopped follower reports passage wait, but does not accumulate stuck/replan time while intentionally yielding. Motion is still swept by the normal Godot collision body, and route replacement clears temporary traffic state.

The head-on lane is limited to geometry with room for two capsules. Truly single-file openings (and mixed vehicle/infantry queues) still need a traffic admission/reservation system. This does not bypass walls, move possessed units automatically, change unit collision layers, or alter route destinations.

The RTS HUD distinguishes movement from route readiness and explains held/blocked/passage states for friendly selected units only. Order acknowledgments and endpoint marks are transient and read from accepted commands; the existing marker preference is preserved. Reordering the same selected roster does not change its receipt identity. ASTRA 6.3 Ultra reviewed the crowd design and RTS interface in two separate local Codex CLI runs, without tool calls, game tests, or direct file edits. Applied the clearance, actual arrival, ownership, and truthful-state recommendations; formal single-file admission is deferred.

## Verification

Native Godot physics in the regular Quick Battle field at 60 fixed steps/s, matching 2.5 m controlled rail fixture on two generated seeds. The old 81214 build gave 0/8 arrivals after 600 steps, with a longest measured stall of 504 steps. The new build gave 8/8 on both 81214 and 81213, no seam bypass and no continuous stall in the two fixtures. On open terrain all eight still arrived, and a replacement order redirected an in-flight unit. Rendered 1080p FPS remains unmeasured.
