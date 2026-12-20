# Adaptive foot contact pilot

In the detailed close-range animation solve, a planted boot estimates
its support normal from the same terrain surface the actor uses. On
smooth shallow ground this keeps the stock two samples per foot. A
steep axis can check the opposite side once to separate an actual
slope from a ledge. If the two sides disagree, the boot favors the
quieter supporting side instead of pitching through the break.
Swinging boots still use the stock path; far RTS views do no extra
contact work. The opt-in does not move the actor, change collision or
routes, change bone scales, or modify the camera.

With local approved operator assets, the new headless test compared the
same 360-tick procedural crossing with the flag on and off. Actor height
traces matched exactly. Both runs recorded 54 locked-foot samples and
zero bone scale drift. Maximum gap measured roughly 6.4 mm with the
pilot and 6.8 mm stock in this one run; this is not a broad accuracy or
FPS claim. Mock profiles separately prove shallow/steep slopes, ledges,
invalid input and the flat-ground sampling budget. The real test also
checks distant animation sampling is skipped.

Use the Windows **Foot Contact A/B** launcher to compare the two builds
visually, with R to replay and Tab to change camera distance. The dry
launcher verifies the detailed rig crossing. Native appearance and cost
still need a visible run.