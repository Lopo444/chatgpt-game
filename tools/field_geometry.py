"""Run from project root with Blender -b --factory-startup -P tools/build_field_models.py."""
import bpy, math, random, json
from pathlib import Path
from mathutils import Vector, Euler
from math import sin,cos,pi
random.seed(16)
root=Path.cwd()
stats={}
olive='686e49'; shade='404735'; sand='928763'; steel='373c39'; black='222628'; glass='395967'; light='bfaf86'
def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system='METRIC'
def part(name,offset=(0,0,0)):
    global verts,faces,colors,label,origin
    verts=[];faces=[];colors=[];label=name;origin=Vector(offset)
def solid(pos,size,c,n=4,taper=1,shift=(0,0),rot=(0,0,0),rounding=False):
    k=len(verts)
    mat=Euler(rot).to_matrix()
    for layer in (0,1):
        r=taper if layer else 1
        for j in range(n):
            a=2*pi*(j+.5)/n
            f=.5*r/(cos(pi/n) if not rounding else 1)
            v=Vector((size[0]*cos(a)*f+shift[0]*layer,size[1]*sin(a)*f+shift[1]*layer,size[2]*(layer-.5)))
            verts.append(Vector(pos)+mat@v-origin)
    faces.extend([tuple(range(k+n-1,k-1,-1)),tuple(range(k+n,k+2*n))])
    for i in range(n):
        a=k+i;b=k+(i+1)%n
        faces.append((a,b,b+n,a+n))
    rgb=tuple(int(c[j:j+2],16)/255 for j in (0,2,4))+(1,)
    colors.extend([rgb]*(n+2))
def rod(a,b,r,c,t=1,n=10):
    a,b=Vector(a),Vector(b)
    solid((a+b)/2,(2*r,2*r,(b-a).length),c,n,t,rot=(b-a).to_track_quat('Z','Y').to_euler(),rounding=True)
def finish():
    mesh=bpy.data.meshes.new(label)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    attr=mesh.color_attributes.new(name='Field',type='BYTE_COLOR',domain='CORNER')
    for p,col in zip(mesh.polygons,colors):
        for i in p.loop_indices: attr.data[i].color_srgb=col
    m=bpy.data.materials.get('FieldPaint') or bpy.data.materials.new('FieldPaint')
    m.diffuse_color=(1,1,1,1);m.roughness=.82
    mesh.materials.append(m)
    o=bpy.data.objects.new(label,mesh)
    bpy.context.collection.objects.link(o)
    o.location=origin
    return o
def export(name):
    for folder in ['source/blender','models']:
        (root/'assets'/folder/Path(name).parent).mkdir(exist_ok=True,parents=True)
    stats[name]={o.name:[len(o.data.polygons),list(o.dimensions)] for o in bpy.context.scene.objects}
    bpy.ops.wm.save_as_mainfile(filepath=str(root/'assets/source/blender'/(name+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(root/'assets/models'/(name+'.glb')),export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True,export_yup=True)
