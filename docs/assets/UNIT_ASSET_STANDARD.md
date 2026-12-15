# Unit Asset Standard

- Godot 4.4 `.tscn`; origin at ground center; forward is negative Z; scale 1 unit = 1 meter.
- Gameplay collision, selection, health, weapons and navigation stay in controllers.
- Visual scene may expose `Muzzle`, `TurretPivot`, `SelectionAnchor`, `CameraFocus`, and `CrewExit` Node3D sockets.
- No authoritative gameplay scripts in visual assets.
- Required LOD planning: LOD0 under 35 m, LOD1 35–90 m, LOD2 beyond 90 m as provisional targets.
- Military unit models remain externally managed; code loads the `model_scene` data path.
