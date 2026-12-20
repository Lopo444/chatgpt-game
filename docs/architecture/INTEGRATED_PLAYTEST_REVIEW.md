# Integrated tactical playtest review

This is an opt-in, branch-only review. It leaves the main checkout,
regular campaign saves, existing launchers and regular defaults unchanged.
Install or locate the existing detailed local art separately; never stage
the Git-ignored `assets/local_detail` directory. Use Godot 4.4.1 stable.

- Quick Battle: detailed local soldiers, compact Find Cover, optional
  reinforcement waiting/cancellation and stable living view, layered
  smoke, and shared stance cue/first-person motion. Press Space to
  start the paused field. Use V to switch between RTS and first person.
- Estate: exact furnished portable fixture, one reviewed actor at a time.
  Open the existing door, return to RTS outside, pause, stage the ticket,
  and press Walk in and out. Return to start is available during ingress.
  The displayed room fit derives from capsule clearance and safe exit
  paths; the review does not move a squad at once.
- FPS check: user-started opening and reinforcement churn scenarios on
  two procedural seeds with the detailed art, in both views. Read the
  saved captures and counts before making a deployment-cap recommendation.

Use `tools/verify_integrated_review.ps1 -GodotPath <4.4.1-console-exe>`
for a strictly headless combined functional check. Eight cases cover
Find Cover, reserve flags off/on, living-roster history, smoke pooling,
detailed first-person pose, estate room fit, and physically returning from
a partially completed entry. No 30 FPS claim is made by these checks.
