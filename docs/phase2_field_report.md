# Combined-arms visual integration · Phase 2

Working copy C:\workspace\asset_game, branch feature/military-asset-integration. The local and remote-tracking branch tips both started at 9e85ad4. No push or gameplay-branch changes. The original source packages and pre-existing project, main scene and import metadata changes were preserved.

## What changes in a battle

* Team 0 now uses the supplied M1A2 Abrams and team 1 uses the Leopard 2A5 when the optional models are installed. These are visual variants of main_battle_tank. Neither grants different armor, ammunition, production or purchase rules. Separate hull, turret and gun meshes support yaw, elevation, recoil, muzzle flash and tracer origins. Aim uses the offset turret pivot. Barrel rim coordinates came from OBJ vertices. OBJ exports preserve principal albedo maps, consolidate accessory materials and rely on Godot-generated LODs. No track animation, individual suspension or full vehicle PBR reconstruction.
* The rifle_squad counter uses one Rangers operator with its supplied KSVR weapon. Blender retargets the leg directions from Walk and Sprint, removes travel from movement clips and maps the fall clip to pelvis, spine direction and legs. Idle uses subtle vertical movement. The upper body retains a two-handed pose. Weight import keeps the four strongest influences. The weapon follows the upper spine. Recoil is procedural. Death immediately clears simulation collision and leaves a transient detached visual for seven seconds. A screen notifier suspends invisible animation. Rigid locomotion remains available on the portable model.
* Generated structures retain the seeded sizes, navigation, collision, capacity and garrison system. Three downtown residential meshes use standardized facade inserts, plus a portable house and a new corrugated industrial depot. Entrances, four apertures and exterior cover markers are part of the wrappers. Seated visuals are lowered relative to the opening to avoid floating. At zero integrity the game evicts occupants, removes cover and collision and places low debris. No intermediate damage stages. The generator can stretch architecture and entrances on unusually tall or narrow lots. The inserts are exterior treatments without interiors.
* Spruce geometry replaces the combined trunk and canopy in supported biomes. The two separate miniature trees bundled with the spruce were removed. A shared MultiMesh preserves the original placement and blocker sampling. The desert retains the portable trees. Shared irregular stones replace cubes. Road grain, worn edges, ground variation, procedural sky, fog and non-playable outer hills improve the camera view. The perimeter does not enlarge the playable map.

## Visual-only inventory

The existing F-22A wrapper remains unchanged. The Gazelle replaces the local utility helicopter presentation for inspection. The M1296 Dragoon has a separate wheeled IFV entry. The generic tracked IFV remains available. Other support previews include the M1151 HMMWV, two BTR-82AT configurations, Buk-M3, Stryker M-SHORAD, Ozelot, S-350, S-400 radar, Iskander and F-35A. These entries have no new purchase buttons, autonomous movement, flight, weapons or inventory. Support socket positions are initial references, including nominal points on unarmed equipment. Do not use them as validated weapons. Aircraft rotors are static in the preview.

The local output contains 19 GLBs totaling 272,179,300 bytes. Ten are rebuilt exports including the spruce, three residential assets, two tanks, operator, Dragoon, Gazelle and HMMWV. Nine retain the supplied GLB hierarchies with normalized wrapper orientation and height. The source inventory was reused. Selected input names and SHA-256 values are in tools/detail_inputs.json. Source metadata and available attribution are retained in the local staging directory under each numeric input's origin.json.

The owner's prior review informed local processing. Per-package permission to redistribute was not documented in the inventory. This includes game and mod sources. All supplied derivatives and local wrappers remain under ignored assets/local_detail. Review rights and credits before sharing a build. A Godot export can include ignored assets. Use a clean checkout for a portable distribution. Git alone delivers tools, original scenery, contracts, tests and fallback art. No third-party binary was added to history.

## Validation and evidence

All processing ran locally on Windows. Blender 5.3.1 ran in factory background mode with script auto-execution disabled. Python 3.15 handled file staging. Godot 4.4.1 stable used the RTX 4070 in OpenGL compatibility mode. Headless first import emitted dummy-renderer null texture messages. After import, the graphical run rendered textured assets. Initial simultaneous import and preview produced temporary UID warnings. The final capture ran after the editor finished.

The foundation command ran with both normal selection and FIELD_PORTABLE=1. Both configurations passed main and tactical smoke checks, all 15 regression suites and manifest checks. Existing tests exercise movement, selection, terrain, inventory, purchases, campaign restrictions, save logic, garrison entry, occupancy, exit, destruction and cover removal. The expanded field_visual_test checks the projected firing line, gun elevation, tracer generation, movement clips, idle, death, collision removal, local support sockets and generator markers. No new save schema. No separate manual campaign save round trip or prolonged combat soak.

Local PNG evidence is in tools/reports. field_1920 and field_2560 show live deployment at 1080p and 1440p. armor, combined, soldier and leopard use the paused tactical scene with spawned units. walk, sprint and fall seek clips for inspection. warehouse and ruins show the same generated structure before and after an explicit destruction command. dragoon and the other support images use staged models after hiding the units. They are previews.

### Performance

The benchmark used 72 counters, 30 warm-up frames and 120 sampled frames per view with vsync disabled. Different temporary region settings force the requested biome. Frame time includes submission and game processing. Draws and GPU memory are Godot monitor readings at the sample end. Material counts are distinct scene material instances found on meshes and MultiMeshes.

| View | Buildings | Trees | Setup ms | Resolution | Mean ms | p95 ms | Draws | GPU MiB | Materials |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| Deployment | 29 | 509 | 932 | 1920×1080 | 3.663 | 4.127 | 743 | 238 | 66 |
| Deployment | 29 | 509 | 932 | 2560×1440 | 3.827 | 4.176 | 743 | 249 | 66 |
| Urban | 88 | 127 | 672 | 1920×1080 | 0.908 | 1.822 | 261 | 238 | 67 |
| Urban | 88 | 127 | 672 | 2560×1440 | 1.196 | 2.337 | 261 | 249 | 67 |
| Forest | 29 | 1661 | 675 | 1920×1080 | 3.566 | 3.877 | 275 | 238 | 67 |
| Forest | 29 | 1661 | 675 | 2560×1440 | 3.951 | 4.299 | 275 | 249 | 67 |

Setup includes scene loading and battlefield generation. The first view includes cold loading. Paused 1440p deployment measured 3.840 ms with animation and 2.162 ms with players disabled, a 1.678 ms difference. Results describe these camera views. The RTX 3070 was not tested.

## Reproduction and handoff

From the project root, with the source inventory present, run the following only on a machine authorized to process the matching files. For another machine regenerate the index with its own source paths. Staging verifies hashes and uses a sibling detail_stage directory. Use a fresh staging location for changed packages. The optional build overwrites generated local exports.

    python tools/stage_detail.py
    $blender = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
    & $blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/detail_export.py -- 119 118 108 153 scenery operator
    & $blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/support_catalog.py
    python tools/detail_wrappers.py
    $env:APPDATA = 'C:\workspace\settings'
    $godot = 'C:\Godot\Godot_v4.4.1-stable_win64_console.exe'
    & C:\workspace\portable\Godot_v4.4.1-stable_win64_console.exe --editor --headless --import
    pwsh -NoProfile -File tools/run_foundation_checks.ps1 -GodotPath C:\workspace\portable\Godot_v4.4.1-stable_win64_console.exe
    & $godot --windowed --resolution 1280x720 --script res://tools/field_capture.gd
    & $godot --windowed --resolution 1280x720 --disable-vsync --script res://tools/detail_benchmark.gd

The portable editor is a local copy of Godot 4.4.1 with writable editor settings. The test-only environment flag FIELD_PORTABLE=1 bypasses all optional scenes. The original assets in C:\WT MODELS were read only.

### Change map

* 268c51b adds local resolution in asset_registry.gd, battle_catalog.gd, tactical_unit.gd and field_visual.gd, staging, export, wrapper tooling and focused tests.
* 66b49d4 adds generated industrial and ruin models, support preparation, garrison presentation in rts_demo.gd, scenery generation, ground and road shaders, field_backdrop.gd and muzzle corrections. Blender primitives live in field_geometry.py and are reused by build_field_models.py and build_structures.py.
* 10cfa8e separates wheeled IFV identity, pins source hashes and adds the capture and benchmark tools.

The primary gameplay account should introduce separate equipment definitions, production, formation and inventory bindings before enabling new categories. Check transport capacity, aircraft targeting and altitude, sensor coverage, ammunition, save migration and purchase depletion together. Current generic collision envelopes can underrepresent long hulls. Remaining art work includes independent weapon interchange, hand IK, crouch, prone, reload and nonfatal hit clips, track animation, varied battle damage, and per-model close-range material review. Other inspected options such as the larger Apache and alternate infantry and city files were not promoted. They need additional optimization or separate rig and material work.
