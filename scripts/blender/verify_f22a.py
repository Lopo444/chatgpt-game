"""Validate the standalone GLB in a fresh Blender process."""
from pathlib import Path
import bpy
from mathutils import Vector

path = Path('assets/models/aircraft/f22a_game.glb').resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
assert bpy.ops.import_scene.gltf(filepath=str(path)) == {'FINISHED'}
objects = bpy.data.objects
assert objects['f22a'].parent is None
assert objects['tail_surfaces'].parent == objects['control_surfaces']
assert objects['control_surfaces'].parent == objects['f22a']
assert all(o.parent for o in objects if o.name != 'f22a')
assert {m.name for m in bpy.data.materials} == {'airframe', 'glass'}
images = [i for i in bpy.data.images if i.source == 'FILE']
assert len(images) == 6 and all(i.packed_file and i.size[0] for i in images)
assert not bpy.utils.blend_paths(absolute=True, packed=False)
meshes = [o for o in objects if o.type == 'MESH' and o.name != 'collision']
axes = zip(*(o.matrix_world @ v.co for o in meshes for v in o.data.vertices))
size = Vector([max(a)-min(a) for a in axes])
assert (size - Vector((13.56, 18.995, 4.064))).length < .01
assert all(o.data.uv_layers and o.active_material for o in meshes)
assert sum(len(o.data.loop_triangles) for o in meshes) == 28666
assert len(objects['collision'].data.loop_triangles) == 46
print(path.stat().st_size, size, len(meshes), 'visual meshes, six packed textures')
