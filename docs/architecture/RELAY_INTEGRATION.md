# Relay: plain Move continuity

A hands-off first-person or vehicle peek suspends a friendly unit's
already accepted plain Move. While the player owns the unit, the route
does not run in the background. Returning control can resume the exact
unconsumed waypoints and rebook their current reservation without
issuing a fresh command. Squadmates' orders are not affected.

A manual movement input, Stop, unsafe displacement, changed navigation
grid, replacement command, loss of deployment, withdrawal or battle end
prevents resumption. Reacquiring window focus is not a mode exit and
does not rearm a canceled route. Attack, garrison and AI recovery
orders are not parked.

When saving during an eligible hands-off peek, the current save format
captures the pending plain Move without changing the live view or input
ownership. Loading restores normal RTS movement, not possession.

For ordinary ground orders, the compact result distinguishes accepted
replacement paths from prior paths kept by units with no replacement.
A later accepted click clears the old rejection. Endpoint markers show
only accepted new paths.

Verification: old Quick Battle lost the lead's order on V return and
omitted it from a stationary-peek snapshot. The fixed regression covers
exact remaining waypoints, focus churn, manual travel, Stop, grid
invalidation, unchanged squadmate path, live reservations on release,
and reconstruction of the RTS path. The campaign playthrough writes
a real save while still possessed and reloads it after withdrawal,
verifying the path and RTS ownership. Generated group tests on 81214
and 81213 each kept eight prior routes while assigning 28 replacements.
All checks are headless; no GPU performance claim.
