# Core equipment state and direct-control HUD

The direct-control overlay reads the actor's kit, magazine and existing simulation timers. It does not change what fires, when a shot is simulated, selector state, reload timing, ammo, save schema or input ownership. Ready, no ammunition, manual reload available, safe, unavailable, and a paused capture are separate states. While loading, the bar and peripheral arc derive from the same timer and are never advanced by UI time. Going to RTS and returning uses the same kit and does not reset progress.

The top row shows equipped items only, with numbered controls that fit narrow windows. The lower corner has a compact equipment panel; lockout has a distinct label as well as color (not dependent on color alone). The full key list remains in Help. The new live overlay is shared by normal Quick Battle and campaign direct control.

One discrete equipment request can wait for the current reload or authored sequence to finish. The HUD marks it as queued, not equipped. A newer slot press replaces it; repeating the pending slot cancels. It waits for held action input to release and is discarded when capture is lost, during pause, or on any RTS handoff. The queue is not saved and never buffers a fire action.
