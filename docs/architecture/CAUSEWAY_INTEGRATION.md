# Causeway integration

In ordinary generated local battles an accepted infantry move could stall
behind a stationary squadmate or be pushed off a clear line by avoidance
around a small scenery object. The steering fix reuses the ordinary
large-field sidestep for settled allies and skips the broad small-prop
repulsion halo when the approach segment clears the prop's movement radius.
Neither change disables native body sweeps, changes an assigned destination,
or changes the waypoint or save format. Vehicle, possession, fire-target,
building entry, and large-map steering rules are unchanged.

The headless throughput test uses normal generated fields, their original
friendly spawn positions and objects, and the real right-click handler for
a group of 28. Hostile movement and combat are disabled to isolate friendly
movement. No props or blockers are added. The test picks the narrowest
fully assignable 55-m move from a fixed set of bearings and runs 24 seconds
of fixed simulation. It checks that all orders arrive within tolerance
without changing their assigned destinations, order serials, or collision
layers and masks.

- Forest 81213: stock **25/28**, prop steering only **27/28**, both fixes **28/28**.
- Forest 81219: stock **27/28**, both fixes **28/28**.
- Temperate 81214: stock and candidate **28/28**.

Native collision traces on both forest seeds identified the remaining
one-pawn stall as contact with a stopped squadmate. This is a controlled
simulation result, not a live render FPS or a claim about every map.