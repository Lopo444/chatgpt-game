# Beacon integration

Normal RTS right-clicks now report the committed result in the existing feedback line. A finite ground click with no usable route reports **No route**, a missed terrain ray reports **No ground**, and a mixed outcome distinguishes the units that received a new move from those that kept an earlier route. These receipts acknowledge assignment, not arrival. An accepted-click marker is now anchored to the actual committed endpoint closest to the click, rather than the clicked map location. Nothing draws a positive move marker for total rejection.

The same short-lived receipt is present in the normal game without a launch flag. The optional individual endpoint diamonds remain behind the existing flag. A new click, a new selection, focus loss, Stop or first-person handoff dismisses the move marker and receipt without changing other units' orders. The authoritative planner, terrain, reservations and control handoff remain unchanged.

## Verification

On ordinary generated maps 81210 and 81213, the old build added a second positive marker and displayed only the default status when a finite right-click was denied. The new build preserves both original routes/serials and reservations, puts no marker on the denied click, visibly identifies the failure, and correctly reports a later infantry-only assignment and full recovery. A sealed navigation grid is injected solely as a deterministic test obstacle on real generated terrain; no new scenario or generator feature is added. The test exercises actual input dispatch, selection/marker ownership, compact label fit, focus and the V handoff. No native rendered comparison or frame-rate claim.
