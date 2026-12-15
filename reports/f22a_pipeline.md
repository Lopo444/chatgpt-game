# F-22A unit preparation

[Source inspection](f22a.md) · [Prepared blend](../assets/source/blender/aircraft/f22a_game.blend) · [GLB](../assets/models/aircraft/f22a_game.glb) · [Unit](../scenes/units/aircraft/f22a.tscn)

Source SHA-256 unchanged: f4d0f0bddef2a0de548baf8837ac9987d560d7f1d986dc68ef4472d5c9cc597a.
No base unit/selection component found. Instantiate the wrapper, not the raw GLB:
the CharacterBody3D is in selectable, uses floating motion and has a ray-pickable
convex shape. No controller, camera, UI or gameplay logic. Project direct Blender
import is disabled so scans use runtime GLBs without prompting for Blender.
The GLB import settings keep textures embedded (Basis Universal) and LODs enabled.

- 28,666 → 28,666 visual triangles (0% reduction). 19 UV-mapped meshes.
  No zero-area faces detected. An elevated ray escaped from a cockpit sample;
  occlusion was not established, so no cockpit removal or decimation. Removed
  48 source empties, camera, light and unused material. No animation or rig.
- 13.5606 m wide × 18.9952 long × 4.0638 high. Centered on visual bounds,
  leveled, forward -Z and up +Y in Godot. No rescale. Both albedos have
  constant full alpha; omitted alpha links to avoid unnecessary blending.
  Two materials, six embedded PNGs, no external dependencies. 11,535,328 bytes.
- Eight separate control meshes retain authored local pivot frames under
  control_surfaces and tail_surfaces. Landing gear remains a single mesh;
  its source origin was shared with the body, not a verified hinge. Six
  independent panels retain their transforms. Wings, fixed tail and engine
  details have no independent source meshes; left in the body without
  artificial group nodes. No weapon-specific identification or markers.
- Godot generated LOD buffers on 17 visual meshes including the fuselage.
  No manual LODs. A hidden 25-point, 46-triangle convex envelope of fuselage
  extrema supplies the wrapper's ConvexPolygonShape3D. The GLB contains
  28,712 triangles including that proxy. The check compares every proxy
  face point, casts a physics ray, checks the eight controls and gear, and
  verifies texture bindings, dimensions, visual triangle count and LOD data.
- Manual review: compare canopy opacity, normal maps, silhouette and LOD
  transitions at gameplay zoom, and preview hinge axes before animating.
  Headless tests cannot certify rendered appearance.

Suggested manifest (not registered):

~~~json
{"asset_id":"air_f22a","category":"aircraft","triangle_count":28666,"material_count":2,
 "scene":"res://scenes/units/aircraft/f22a.tscn","animation":"none",
 "optimization":"hierarchy_cleanup_auto_lod","validation":"runtime_pass_visual_review_pending"}
~~~

## Execution log

Blender 5.3.1 (6dba84d904e6); Godot 4.4.1.stable.official.49a5bc7b6.
From repository root, successful commands below exited 0. The preparation
regenerates the two game outputs, not the downloaded file. Export warned
about first-sampler selection for a combined texture; reimport verified six
packed maps. The temporary work copy was removed after comparison.

~~~bash
LD_LIBRARY_PATH=/tmp/blibs/usr/lib/x86_64-linux-gnu /tmp/blender-5.3.1-linux-x64/blender --version | head -3
/tmp/Godot_v4.4.1-stable_linux.x86_64 --version
cp --update=none assets/models/aircraft/F22A.blend assets/source/blender/aircraft/f22a_work.blend
LD_LIBRARY_PATH=/tmp/blibs/usr/lib/x86_64-linux-gnu /tmp/blender-5.3.1-linux-x64/blender --background --factory-startup --disable-autoexec --python-exit-code 1 assets/source/blender/aircraft/f22a_work.blend --python-expr "import bpy; print([(o.name,len([p for p in o.data.polygons if p.area==0]),o.data.has_custom_normals) for o in bpy.data.objects if o.type=='MESH']); print([(m.name,m.surface_render_method) for m in bpy.data.materials])"
LD_LIBRARY_PATH=/tmp/blibs/usr/lib/x86_64-linux-gnu /tmp/blender-5.3.1-linux-x64/blender --background --factory-startup --disable-autoexec --python-exit-code 1 assets/source/blender/aircraft/f22a_work.blend --python-expr "import bpy,numpy as np; exec('for i in bpy.data.images:\n if i.name in [\'Raptor\',\'vitre\']:\n  a=np.empty(len(i.pixels),np.float32); i.pixels.foreach_get(a); print(i.name,np.percentile(a[3::4],[0,50,100]))')"
LD_LIBRARY_PATH=/tmp/blibs/usr/lib/x86_64-linux-gnu /tmp/blender-5.3.1-linux-x64/blender --background --factory-startup --disable-autoexec --python-exit-code 1 assets/source/blender/aircraft/f22a_work.blend --python scripts/blender/prepare_f22a.py
cmp assets/source/blender/aircraft/f22a_work.blend assets/models/aircraft/F22A.blend && unlink assets/source/blender/aircraft/f22a_work.blend
LD_LIBRARY_PATH=/tmp/blibs/usr/lib/x86_64-linux-gnu /tmp/blender-5.3.1-linux-x64/blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python scripts/blender/verify_f22a.py
LD_LIBRARY_PATH=/tmp/blibs/usr/lib/x86_64-linux-gnu /tmp/blender-5.3.1-linux-x64/blender --background --factory-startup --disable-autoexec --python-exit-code 1 assets/source/blender/aircraft/f22a_game.blend --python-expr "import bpy; print(bpy.utils.blend_paths(absolute=True,packed=False),list(bpy.data.materials.keys()))"
timeout 90 /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --editor --import && /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --quit && /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . res://scenes/units/aircraft/f22a.tscn --quit && /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --script res://scripts/blender/check_f22a.gd
set -e; scratch=$(mktemp -d); cp --parents project.godot assets/models/aircraft/f22a_game.glb{,.import} scenes/units/aircraft/f22a.tscn scripts/blender/check_f22a.gd "$scratch"; cd "$scratch"; sed -i s@scenes/main.tscn@scenes/units/aircraft/f22a.tscn@ project.godot; timeout 90 /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --editor --import; /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --script res://scripts/blender/check_f22a.gd
~~~

Earlier diagnostics and exceptions:

- Initial copy to /tmp failed (read-only); the following missing-file probe
  returned 0 despite a Blender read error. Repeated on the workspace copy.
- First editor scan was terminated (143); retry with Keep sidecars timed
  out (124). Sandbox blocked editor sockets. Disabling direct blend imports
  resolved the stall. Default texture extraction and subsequent conversion
  to embedded mode both exited 0; conversion logged stale extracted UIDs.
- The first isolated import omitted the game main scene (exit 0 with missing
  scene errors); the corrected isolated command above uses the unit instead.
  Fresh headless import exits 0 but logs “Parameter t is null” at dummy
  texture_storage.h:107 on save. No such error on subsequent project checks
  or scene runs. Texture resources have nonzero dimensions at runtime.
- The check command above also ran during development: tree/LOD probes 0,
  two hull mismatch runs 1 (convex helper quantization), duplicate render
  vertex run 1. Using the 25 unique imported positions fixed the mismatch.
  Final project import, main, unit and physics validation all passed.

~~~bash
LD_LIBRARY_PATH=/tmp/blibs/usr/lib/x86_64-linux-gnu /tmp/blender-5.3.1-linux-x64/blender --background --factory-startup --disable-autoexec --python-exit-code 1 /tmp/f22a_work.blend --python-expr "import bpy; print([(o.name,len([p for p in o.data.polygons if p.area==0]),o.data.has_custom_normals) for o in bpy.data.objects if o.type=='MESH']); print([(m.name,m.surface_render_method) for m in bpy.data.materials])"
/tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --editor --import
timeout 90 /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --editor --import
set -e; scratch=$(mktemp -d); cp --parents project.godot assets/models/aircraft/f22a_game.glb{,.import} scenes/units/aircraft/f22a.tscn scripts/blender/check_f22a.gd "$scratch"; cd "$scratch"; timeout 90 /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --editor --import; /tmp/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --script res://scripts/blender/check_f22a.gd
~~~
