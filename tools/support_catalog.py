"""Blender background pass for a local, visual-only library. Keeps source hierarchies."""
from pathlib import Path
import bpy,json,shutil
from mathutils import Vector
root=Path('assets/local_detail')
catalog={39:'btr82at',40:'btr82at_kornet',41:'buk_m3',73:'f35a',98:'iskander',115:'stryker_shorad',142:'ozelot',151:'s350',152:'s400_radar'}
for number,key in catalog.items():
    folder=Path('../detail_stage')/str(number)
    file=next(folder.glob('*.glb'))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(file.resolve()))
    objs=list(bpy.context.scene.objects)
    points=[o.matrix_world@Vector(v) for o in objs if o.type=='MESH' for v in o.bound_box]
    offset=min(v.z for v in points)
    height=max(v.z for v in points)-offset
    origin=next((o.matrix_world.translation for o in objs if o.name=='Canon_01'),Vector((0,0,height/2)))
    shutil.copyfile(file,root/(key+'.glb'))
    lines=['[gd_scene load_steps=2 format=3]',f'[ext_resource type="PackedScene" path="res://assets/local_detail/{key}.glb" id="1"]',f'[node name="{key}" type="Node3D"]','[node name="Model" parent="." instance=ExtResource("1")]',f'position = Vector3(0,{-offset},0)','rotation = Vector3(0,1.57079633,0)']
    for name,p in [('SelectionAnchor',(0,height+.2,0)),('CameraFocus',(0,height*.44,0)),('Muzzle',(-origin.y,origin.z-offset,-origin.x))]:
        lines.extend([f'[node name="{name}" parent="." type="Marker3D"]',f'position = Vector3{p}'])
    (root/(key+'.tscn')).write_text('\n'.join(lines)+'\n')
    print(key,height)
