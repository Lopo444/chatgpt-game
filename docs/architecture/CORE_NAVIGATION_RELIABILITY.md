# RTS navigation reliability and confirmed endpoints

- Static obstacles, underlying terrain, and transient terrain blockers are tracked independently. Clearing one source cannot reopen a still-occupied cell. Blocker refresh prefilters distant simple obstacles while retaining the exact check for authored multi-piece shapes.
- The navigation revision increments once per passability-changing batch, not on same-state updates. Autonomous recovery may use that signal for its bounded recheck schedule. Player-issued routes are not silently replaced by a planning receipt.
- Blocked clicks use a repeated-free symmetric search: nearest valid grid cell by squared distance, deterministic tie break, a nine-cell search bound. Unlike a row-first square sweep, a nearby open cell on one side is not missed for a more distant corner.
- For enabled RTS order clarity, a short-lived diamond marks the actual endpoint of each of the first 12 accepted actors, not where the cursor happened to point. Partial assignment remains amber; failed orders do not draw previous endpoints. Selection changes, lost focus, RTS-to-direct handoff and timeout clear the presentation. No extra path query is used to render these marks.

## What the Steam reviews changed

These are intentionally sampled player reports, not a claim about all players or current game versions.

- [Gates of Hell: negative reviews](https://steamcommunity.com/app/400750/negativereviews/?browsefilter=toprated&l=english) describe stuck units, mandatory micromanagement and unclear unavailable equipment. [Positive and mixed reviews](https://steamcommunity.com/app/400750/reviews/?browsefilter=toprated&l=english) praise optional direct control and interactive battlefields. MERIDIAN should make possession a choice, not the workaround for broken orders.
- [Men of War: Assault Squad 2 reviews](https://steamcommunity.com/app/244450/reviews/?browsefilter=toprated) praise the jump from squad management to an individual. Keep the same actor identity, action state and selection when changing cameras.
- [Call to Arms reviews](https://steamcommunity.com/app/302670/reviews/?browsefilter=toprated&l=english) value close control and adjustable pace. Avoid automatically resuming on entry to direct control.
- [WARNO's developer UI overview](https://steamcommunity.com/games/1611600/announcements/detail/5918290951278876984?l=english) shows explicit feedback when a command is blocked. MERIDIAN borrows the principle, not its art or interface. [Broken Arrow reviews](https://steamcommunity.com/app/1604270/reviews/?browsefilter=toprated&l=english) are a reminder to make ordinary skirmishes and save continuity first-class, not rely on a scripted showcase.

Verification: generated Quick Battle terrain coverage, overlapping blockers removed in both orders, exact nearest endpoint on a covered fixture, ordinary RTS click success/rejection and mode/selection regression. Native graphics review and 1080p performance measurement remain separate.
