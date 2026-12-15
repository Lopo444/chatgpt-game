# Optimization Roadmap

## P0 correctness
- Zero parser errors and mixed indentation.
- One canonical scene per mode.
- Validate `res://` paths and JSON.
- Replace stringly typed `call()` boundaries with contracts where practical.

## P1 CPU
- Spatial hash for target acquisition and nearby-unit separation.
- Target scans at 2–4 Hz instead of every physics frame.
- Navigation replans under 0.5 per unit per second.
- Batch reservation cleanup and avoid full Dictionary scans.
- Objective capture via area membership or spatial index.

## P2 rendering
- MultiMesh foliage and repeated props.
- LOD/HLOD for buildings and vehicles.
- Chunked terrain and visibility ranges for Large/Huge.
- Avoid unique materials per generated instance.

## P3 memory/loading
- Cache definitions and PackedScenes.
- Stream map chunks and release distant tactical decoration.
- Pool tracers, order markers and transient effects.

## Provisional budgets
Medium generation <2 s, Large <5 s, Huge <12 s; 100 active units target 60 FPS and 200 target at least 30 FPS on the stated RTX 3070/4070 development machines. Benchmark before treating these as commitments.
