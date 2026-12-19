# MERIDIAN Phase 6G — Infantry presentation

Local Windows build on the RTX 4070, Godot 4.4.1 stable, branch `feature/infantry-phase6g`, starting at `0c94265`.

## Implementation

Verified and reused all 24 Phase 4 clips and the operator skeleton. No imports. TacticalUnit still determines movement, ammunition, firing, injuries and posture. The mixer blends gaits and timed actions. A single correction after playback keeps a cross-fade from overwriting planted feet. Velocity, acceleration, turn rate, target direction, suppression and wound state drive stride, pivot, shoulder aim, lean and reactions.

Nearby boots lock in world space. Two-bone solves, pelvis compensation, slope alignment and shorter downhill strides use the live deformed surface. Foot correction fades from 14 to 23 m. Upper-body corrections run through 40 m. Visible actors beyond 50, 75 and 120 m sample at approximately 20, 13 and 8 Hz respectively.

Rifle and pistol profiles define separate wrist, support, reach, mount, draw and magazine offsets. Detailed nearby reloads follow the magazine mesh. FPS uses the existing rigid hands with socket motion, filtered sway, posture offsets, ADS settling and recoil clearance. Fabric and helmet finish overrides share materials. No new inventory, input or simulation logic.

## Validation

11 runs passed. Detailed footwork, motion, fire control, field play, deformation, combat, equipment, vehicle and damaged site tests plus portable motion and graphical direct control. The latter exercised captured yaw, pitch, ADS, shots, equipment and mode transitions with routed input events. Physical mouse and RustDesk were not independently tested.

A unit crossed a crater with a 1.05 m measured descent. Across 51 locked foot samples including deceleration, mean absolute contact error was 0.78 mm and peak error was 18.50 mm. These are ankle and toe estimates on one traversal. Severe slopes, prone poses and individual fingers can still clip. Medical dressings retain their instant interaction. No separate heavy, unarmed or medical animation set was added.

15 local PNGs in `C:\workspace\FieldDelivery6G` show staged poses in the live tactical scene, including movement, crater traversal, injury, both weapons, reloads, FPS and RTS. After the regression pass and timings, a close-up revealed a detached magazine during extraction. The final hand correction was checked separately in graphical rifle and pistol reloads. The capture driver passed Godot's script check.

## Performance

Compatibility renderer, 1920 × 1080, VSync off. One standard 15-second run per size.

| Actors | Mean FPS | p95 frame | Worst frame | Shots | Result |
|---|---:|---:|---:|---:|---|
| 72 | 409.79 | 5.974 ms | 47.103 ms | 308 | Raw timing only |
| 300 | 80.04 | 27.011 ms | 82.805 ms | 569 | Passed |

The 72-actor run progressed 15.13 simulation seconds with 40 decisions. All 73 participants including the purchased unit survived, so the wrapper rejected the sample under its casualty requirement. The 300-actor run ended with 296 of 301 alive. No reruns or 150-actor benchmark. Logs and captures remain outside Git.
