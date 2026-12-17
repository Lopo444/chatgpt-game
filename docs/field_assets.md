# Tactical asset handoff

Base 254c6b0, branch feature/military-asset-integration. Work took place in C:\workspace\asset_game because the Documents checkout is read-only in this session. The original checkout and all source packages are unchanged.

## What plays

The two existing combat definitions load original low-poly visuals through the manifest. Each rifle counter shows one helmeted rifleman with a rigid stride, fixed rifle, grip and eye markers. The generic tank has independent hull, turret and barrel pivots. The visual controller reparents the muzzle and roof mount when instantiated. Tracers start at the visible muzzle. Combat rolls, navigation clearance, saves, inventory, deployment and prices remain authoritative in existing code. Physical footprints remain abstract and the tank can overhang its collision radius.

Temperate small buildings scale with the generated collision box. Two door markers and four openings drive existing garrison logic. Destruction uses the existing hide and release behavior. Other buildings retain their generator. Forest crowns use one shared imported mesh in the existing MultiMesh. Ground variation applies when no biome texture exists. Roads share the same heightfield.

## Visuals awaiting gameplay definitions

The tracked IFV, utility helicopter and existing F-22A are visual-only registry entries. The F-22A wrapper hides the white collision mesh. Check rights before distributing the existing aircraft. No third-party package was added. The helicopter has a rotor pivot and a nominal forward socket, no modeled gun. The IFV shares the tracked chassis. Neither is a new purchase.

For the primary account, add distinct IDs to the tactical catalog, equipment reserves and production programs together. Define movement and weapons, aircraft altitude and targeting, formation eligibility, purchases and save migration before enabling those entries. Test depletion, purchase refusal and campaign round trips. Do not alias them to tank inventory.

Further art work includes skeletal infantry, hit and death clips, weapon swaps, animated running gear, damage meshes, additional biome kits, textures and distance testing. Current models are stylized. They do not reach photographic fidelity.

## Reproduction

Run from the checkout with Python 3.15.3 and PowerShell 7. The inventory is local and ignored because it includes absolute source paths. Null fields mean unknown. Read details per model for measured fields. OBJ bounds use source units and glTF accessor bounds are local. FBX animation counts refer to stacks. Identity and use hints are filename guesses. Inspect rights separately.

    python tools/index_models.py "C:\WT MODELS" > ..\packages.json
    python tools/model_metadata.py ..\packages.json tools/reports/field_inventory.json
    & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python-exit-code 1 -P tools/build_field_models.py
    python tools/wrap_field_models.py

The last two commands regenerate authored sources, exports, scenes and manifest entries. Review edits before regenerating. The scan covered 194 files including 156 ZIPs, two RARs and 82 nested archive references. Of 226 candidate entries, 195 yielded metadata and 31 only a listing or hash. Detected 13 repeated member hashes and two repeated package hashes. The Cheytac directory also had an OBJ suffix and was excluded. The actual nested OBJ was read. Yamato declares CC BY 4.0 by tanklover, 289125 triangles, retained in inventory with attribution. No naval gameplay exists here. Unverified rights block archive integration.

## Validation

Local Blender 5.3.1 and Godot 4.4.1. Use the graphical editor for initial import. Headless first import produced null texture parameter messages on multiple GLBs. Subsequent editor checks and graphical rendering succeeded. The sandbox required a portable copy of the installed Godot binaries with an empty _sc_ file and APPDATA pointed to C:\workspace\settings for writable log and settings paths.

    pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath C:\workspace\portable\Godot_v4.4.1-stable_win64_console.exe
    & C:\Godot\Godot_v4.4.1-stable_win64_console.exe --windowed --resolution 1280x720 --script res://tools/field_capture.gd

Passed main and tactical smoke checks and 15 regression suites including field_visual_test. Coverage includes marker contracts, gun elevation with a raised target, stride, selection, purchases, garrison entry and destruction, campaign inventory and existing save tests. No separate manual save round trip. Huge tactical startup was 49.9 ms with 72 counters in the recorded run.

The capture tool runs rts_demo with live simulation, then pauses for close-ups and visual-only previews. RTX 4070 OpenGL compatibility, 45 frames per sample after warmup. Both 1920x1080 and 2560x1440 averaged 4.16 ms with 342 draw calls at capture. Frame pacing appears capped. This is a short deployment view, not a sustained combat benchmark. Full captures and inventory live under tools/reports in the working copy and are excluded from Git.
