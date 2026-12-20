# RTS command clarity pilot

Use `--rts-command-clarity` to enable the existing compact HUD's
read-only command summaries. No persistent panel or command is added.

- A ground move displays how many selected units received a new route.
  A partially routed selection also shows how many did not. A rejected
  point displays “No move assigned” and does not draw an accepted marker.
- Receipts survive a paused simulation for up to 2.7 seconds of wall time,
  and clear on a new click, selection change, stop, direct control, focus
  loss, or battle end. “Assigned” is not a promise of arrival.
- Multi-selection status describes the whole group. Hovering an existing
  roster chip shows its individual status and, when moving, the assigned
  grid destination.
- Confirmed markers follow terrain instead of assuming a flat height.
  Route planning, unit movement, simulation, and save data are unchanged.

Test with `res://tests/rts_command_clarity_test.gd` using the flag on and
off. It exercises genuine RTS right-click input against a generated
battlefield, rejection, responsive roster hover, group changes, focus loss,
stop, and receipt expiration. The existing compact command-dock regression
also runs in both modes. This is a headless interaction check, not a
rendered screenshot or visual layout sign-off.