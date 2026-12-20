# FPS/RTS combined review

## References and decisions

- [Squad launch footage](https://www.youtube.com/watch?v=UDnUD73gRXk): eye-level foreground parallax and restrained overlays keep attention on the scene. Keep MERIDIAN's camera steady; show movement state only when it explains something.
- [Men of War: Assault Squad 2 launch footage](https://www.youtube.com/watch?v=sqybvSKz550) and [official manual](https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/244450/manuals/Men_of_War-Assault_squad2-manual-VIEW.pdf): the overhead view leaves room for the map, with details tied to the selected squad; retain the compact deck.
- [Gates of Hell direct-control tutorial](https://www.youtube.com/watch?v=o7-Rc0_LSQk&t=120s): the selected unit stays identifiable during the change in camera scale. Make MERIDIAN's return to the same squad a regression, not just a visual expectation. [Original Call to Arms](https://store.steampowered.com/app/302670/Call_to_Arms) is the separate reference for first-person infantry control.

Gemini reviewed presentation concepts; DeepSeek critiqued state ownership.
Adopt the useful constraints, not unsupported numeric performance targets:
keep visual feedback separate from gameplay; make a Move receipt reflect
the actual route result, and never show a stale confirmation for a newly
selected squad. No third-party footage, assets, or code are shipped.

## Use

The mixed-mode review launcher in the project folder starts a small generated
field with three detailed infantry selected. Try a Move order in RTS,
then V, movement and stance transitions, and V back to the same group.
It refuses schematic replacement characters if the local approved art
is unavailable. The review does not load an existing save, launch a
visible game unattended, or change regular-battle defaults.

The dry path checks the actual handoff, camera, selection and unit data.
In-game visual comfort and frame pacing still require a visible run.