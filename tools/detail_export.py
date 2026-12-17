"""Local build from staged, approved inputs. Run Blender with --disable-autoexec."""
import bpy, sys, math, json
from pathlib import Path
from mathutils import Vector, Matrix
from collections import defaultdict
out=Path('assets/local_detail').resolve()
out.mkdir(exist_ok=True)
def load(key):
    global folder
    folder=Path('../detail_stage')/str(key)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for f in folder.iterdir():
        file=str(f.resolve())
        if f.suffix.lower()=='.obj':bpy.ops.wm.obj_import(filepath=file)
        if f.suffix.lower()=='.fbx':bpy.ops.import_scene.fbx(filepath=file,use_anim=False)
        if f.suffix.lower()=='.glb':bpy.ops.import_scene.gltf(filepath=file)
    bpy.context.view_layer.update()
def meshes():
    return [o for o in bpy.context.scene.objects if o.type=='MESH']
def join(group,name,origin=(0,0,0)):
    bpy.ops.object.select_all(action='DESELECT')
    for o in group:
        w=o.matrix_world.copy()
        o.parent=None
        o.matrix_world=w
        o.select_set(True)
    bpy.context.view_layer.objects.active=group[0]
    if len(group)>1:bpy.ops.object.join()
    o=group[0]
    o.data.transform(Matrix.Translation(-Vector(origin))@o.matrix_world)
    o.matrix_world=Matrix.Translation(origin)
    o.name=name
    bpy.ops.object.material_slot_remove_unused()
    return o
def paint(m,filename,limit=1024,normal=None):
    m.use_nodes=True
    nodes=m.node_tree.nodes
    nodes.clear()
    links=m.node_tree.links
    shader=nodes.new('ShaderNodeBsdfPrincipled')
    shader.inputs['Roughness'].default_value=.78
    shader.inputs['Base Color'].default_value=(.084,.096,.063,1)
    links.new(shader.outputs[0],nodes.new('ShaderNodeOutputMaterial').inputs[0])
    for path in (filename,normal):
        if not path or not (folder/path).exists():continue
        img=bpy.data.images.load(str((folder/path).resolve()),check_existing=True)
        if not img.has_data:img.pixels[0]
        if max(img.size)>limit:
            img.scale(*(max(1,int(v*limit/max(img.size))) for v in img.size))
            img.pack()
        node=nodes.new('ShaderNodeTexImage')
        node.image=img
        if path==normal:
            img.colorspace_settings.name='Non-Color'
            norm=nodes.new('ShaderNodeNormalMap')
            links.new(node.outputs[0],norm.inputs['Color'])
            links.new(norm.outputs[0],shader.inputs['Normal'])
        else:links.new(node.outputs[0],shader.inputs['Base Color'])
def export(name):
    print('RESULT',name,[(o.name,len(o.data.polygons),len(o.data.materials)) for o in meshes()],flush=True)
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_animations=False,export_yup=True,export_cameras=False,export_lights=False,export_image_format='AUTO',export_jpeg_quality=86)
def armor(key):
    load(key)
    maps={}
    for line in next(folder.glob('*.mtl')).read_text(errors='replace').splitlines():
        if line.startswith('newmtl '):mat=line[7:].strip()
        if line.startswith('map_Kd '):maps[mat]=Path(line[7:].strip()).name
    for m in bpy.data.materials:
        fname=maps.get(m.name)
        paint(m,fname,1024 if fname and any(t in fname for t in ['body','turret','fuse','tail','track','wheel']) else 512)
    groups=defaultdict(list)
    pivots={119:((0,-.42,1.55),(.02,1.73,1.9)),108:((0,-.46,1.54),(-.07,1.63,1.91)),118:((0,-1.38,2.5),(0,-.64,3.03)),153:((0,-.15,1.55),(.12,-5.91,.68))}
    center,breech=pivots[key]
    flip=Matrix.Rotation(math.pi,4,'Z')
    for o in meshes():
        o.matrix_world=flip@o.matrix_world
        n=o.name.lower()
        bounds=[o.matrix_world@Vector(v) for v in o.bound_box]
        h=sum(v.z for v in bounds)/8
        part='Hull'
        if key==153:
            if 'prop01_1' in n:part='Rotor'
            elif 'prop01_2' in n:part='TailRotor'
        elif any(t in n for t in ('gun_barrel','bone_gun','gun_mask')):part='Gun'
        elif any(t in n for t in ('turret','mg_aa','optic_commander')) or h>center[2]+.18:part='Turret'
        groups[part].append(o)
    for part,group in groups.items():
        pivot={'Turret':center,'Gun':breech,'Rotor':center,'TailRotor':breech}.get(part,(0,0,0))
        obj=join(group,part,pivot)
        # Consolidate small accessories while keeping the larger painted surfaces.
        base=None
        for slot in obj.material_slots:
            filename=maps.get(slot.material.name,'')
            if not any(t in filename for t in ['body','turret','track','wheel','gun','fuse','tail','glass','camo','prop','armor']):
                if base is None:base=slot.material
                else:slot.material=base
        for poly in obj.data.polygons:
            if obj.data.materials[poly.material_index]==base:poly.material_index=list(obj.data.materials).index(base)
        bpy.ops.object.material_slot_remove_unused()
    export({119:'abrams',108:'leopard',118:'dragoon',153:'gazelle'}[key])
for arg in sys.argv[sys.argv.index('--')+1:]:
    if arg.isnumeric():armor(int(arg))
def scenery():
    load(61)
    for m in bpy.data.materials:
        f=next((f.name for f in folder.glob('*.jpeg') if f.stem.lower()==m.name.lower()+'_dif'),None)
        paint(m,f)
    for index in (2,3,4):
        o=bpy.data.objects['Downtown_Residential_'+str(index)]
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        o.data.transform(o.matrix_world)
        o.matrix_world=Matrix.Identity(4)
        bpy.context.view_layer.update()
        points=[Vector(c) for c in o.bound_box]
        center=sum(points,Vector())/8
        center.z=min(v.z for v in points)
        o.data.transform(Matrix.Diagonal(Vector((8/o.dimensions.x,8/o.dimensions.y,7/o.dimensions.z,1)))@Matrix.Translation(-center))
        bpy.ops.export_scene.gltf(filepath=str(out/('block%d.glb'%index)),use_selection=True,export_animations=False)
    load(160)
    for part in meshes():
        if 'mini_tree' in part.name:bpy.data.objects.remove(part,do_unlink=True)
    tree=join(meshes(),'Spruce')
    bpy.context.view_layer.update()
    tree.data.transform(Matrix.Scale(8/tree.dimensions.z,4)@Matrix.Translation((0,0,-min(v[2] for v in tree.bound_box))))
    for m in tree.data.materials:m.use_backface_culling=False
    export('spruce')
    load(116)
    for m in bpy.data.materials:paint(m,m.name.rsplit('_',1)[0]+'.png')
    obj=join(meshes(),'Chassis')
    bpy.context.view_layer.update()
    obj.data.transform(Matrix.Rotation(math.pi/2,4,'Z')@Matrix.Translation((0,0,-min(v[2] for v in obj.bound_box))))
    export('scout')
if 'scenery' in sys.argv:scenery()
def sample(key):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    file=next((Path('../detail_stage')/str(key)).glob('*.fbx'))
    bpy.ops.import_scene.fbx(filepath=str(file.resolve()))
    rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    frames=[]
    for t in range(1,{24:121,23:91,15:101}[key],2):
        bpy.context.scene.frame_set(t)
        frames.append({b.name:rig.matrix_world@b.head for b in rig.pose.bones})
    return frames
def operator():
    motions={'walk':sample(24),'sprint':sample(23),'fall':sample(15)}
    load(147)
    for m in bpy.data.materials:
        n=m.name.split('.')[0]
        paint(m,n+'_Base_color.png' if n!='Eyelashes' else 'eyelashes01.png',1024,n+'_Normal_OpenGL.png')
    rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
    body=next(o for o in meshes() if o.modifiers)
    rifle=join([o for o in meshes() if o!=body],'Carbine')
    axis=Vector((.8661,-.2673,-.4223)).normalized()
    turn=axis.rotation_difference(Vector((0,-1,0))).to_matrix().to_4x4()
    rifle.data.transform(Matrix.Translation((-.093,-.323,1.395))@turn@Matrix.Translation((.05,.27,-1.23)))
    bpy.context.view_layer.update()
    print('TIP',min(v.co.y for v in rifle.data.vertices))
    # Attach the weapon to the upper spine. All clips preserve the two-handed grip.
    rifle.parent=rig
    rifle.parent_type='BONE'
    rifle.parent_bone='mixamorig:Spine1'
    bpy.context.view_layer.update()
    rifle.matrix_world=Matrix.Identity(4)
    bpy.context.view_layer.update()
    def bone(name):return rig.pose.bones['mixamorig:'+name]
    def orient(name,direction):
        b=bone(name)
        current=rig.matrix_world@b.matrix
        v=rig.matrix_world.to_3x3()@(b.tail-b.head)
        rotate=v.rotation_difference(direction).to_matrix().to_4x4()
        updated=rotate@current
        updated.translation=current.translation
        b.matrix=rig.matrix_world.inverted()@updated
        bpy.context.view_layer.update()
    for side,elbow,wrist in [('Left',(.22,-.191,1.295),(-.025,-.445,1.314)),('Right',(-.235,-.102,1.205),(-.141,-.302,1.33))]:
        for limb,dest in [('Arm',elbow),('ForeArm',wrist)]:
            orient(side+limb,Vector(dest)-rig.matrix_world@bone(side+limb).head)
    default={b.name:b.matrix_basis.copy() for b in rig.pose.bones}
    bpy.context.scene.render.fps=30
    rig.animation_data_create()
    for clip,frames in dict(idle=[None]*31,**motions).items():
        rig.animation_data.action=None
        for j,pose in enumerate(frames):
            for b in rig.pose.bones:b.matrix_basis=default[b.name]
            bpy.context.view_layer.update()
            hips=bone('Hips')
            offset=Vector((0,0,.007*math.sin(j*math.pi/15)))
            if pose:
                if clip=='fall':
                    pos=pose['pelvis']
                    offset=Vector((pos.x,pos.y,pos.z*.88-.9))
                    orient('Hips',pose['Head']-pos)
                else:offset.z=(pose['Pelvis'].z-.97)*.85
                for side in ['Left','Right']:
                    s=side[0]
                    keys=[k+'_'+s.lower() for k in ('thigh','calf','foot','ball')] if clip=='fall' else [s+'_'+k for k in ('Hip','Knee','Ankle','Foot')]
                    for k,limb in enumerate(['UpLeg','Leg','Foot']):
                        if keys[k+1] in pose:
                            orient(side+limb,pose[keys[k+1]]-pose[keys[k]])
            local=hips.matrix.copy()
            local.translation+=rig.matrix_world.inverted().to_3x3()@offset
            hips.matrix=local
            hips.keyframe_insert('location',frame=j*2+1)
            for b in rig.pose.bones:
                if not b.name.endswith('_end'):b.keyframe_insert('rotation_quaternion',frame=j*2+1)
        action=rig.animation_data.action
        action.name=clip
        action.use_fake_user=True
    rig.animation_data.action=None
    for b in rig.pose.bones:b.matrix_basis=default[b.name]
    bpy.ops.export_scene.gltf(filepath=str(out/'operator.glb'),export_animation_mode='ACTIONS',export_force_sampling=True,export_yup=True)
if 'operator' in sys.argv:operator()
