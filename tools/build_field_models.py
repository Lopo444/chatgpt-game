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
def armor(ifv):
    start();part('Hull')
    solid((0,0,.81),(2.55,5.4,.86),shade,4,1.09)
    solid((0,0,1.31),(3.08,5.94,.57),olive,4,.87,(0,-.31))
    for s in (-1,1):
        x=1.32*s
        for z in (.09,.92):solid((x,0,z),(.53,5.18,.17),black)
        for i in range(7):
            y=(i-3)*.76
            for radius,d,c in [(.38,.24,black),(.31,.27,olive),(.14,.3,shade),(.072,.32,sand)]:
                rod((x-s*.22,y,.46),(x+s*d,y,.46),radius,c,n=14)
            solid((1.58*s,y,1.08),(.14,.736,.56),[olive,shade,olive,sand][i%4])
            solid((1.66*s,y,1.24),(.025,.39,.045),steel)
        for i in range(23):
            solid((x,(i-11)*.23,.055),(.59,.112,.1),steel)
        solid((x,2.58,1.36),(.24,.12,.13),light)
        for j in range(11):solid((.65*s,-2.51+j*.078,1.61),(.94,.041,.045),steel)
    finish()
    part('Turret',(0,0,1.6))
    w=1.65 if ifv else 2.88
    rod((0,0,1.5),(0,0,1.74),w*.38,steel,n=16)
    solid((0,-.12,2),(w,2 if ifv else 3.27,.68),olive,8,.78,(0,-.19))
    for s in (-1,1):
        solid((s*w*.38,-.53,2.04),(.35,1.24,.44),shade)
        for j in range(4):
            rod((s*w*.373,.12+j*.13,2.1),(s*w*.45,.22+j*.13,2.35),.063,steel)
        rod((s*.38,-.38,2.31),(s*.38,-.38,2.42),.295,shade)
        solid((s*.38,-.33,2.44),(.38,.24,.07),olive)
    rod((-.53,-.81,2.23),(-.57,-.92,3.35),.018,black,.4)
    solid((.38,.39,2.37),(.39,.36,.27),shade)
    solid((.38,.58,2.39),(.29,.025,.14),glass)
    finish()
    part("Gun",(0,.94,2))
    end=3.4 if ifv else 5.35
    rod((0,.52,2),(0,1.72,2),.265,shade,.84)
    rod((0,1.6,2),(0,end,2),.075 if ifv else .137,steel if ifv else olive,.69)
    if not ifv:rod((0,2.9,2),(0,3.55,2),.165,shade)
    rod((0,end-.22,2),(0,end,2),.085 if ifv else .127,steel)
    rod((0,end,2),(0,end+.005,2),.049 if ifv else .09,'0e1011')
    finish();export('vehicles/veh_'+('ifv' if ifv else 'mbt')+'_v01')
armor(False);armor(True)
start()
for s in (-1,1):
    part('LeftLeg' if s<0 else 'RightLeg',(s*.11,0,.91))
    x=s*.12
    rod((x,0,.93),(x,s*.12,.51),.118,olive,.86)
    rod((x,s*.12,.54),(x,s*.17-.08,.14),.097,shade,.78)
    solid((x,s*.12+.072,.51),(.147,.085,.17),sand,6)
    solid((x,s*.17-.025,.094),(.182,.32,.17),steel,6,.79,(0,-.034))
    finish()
part('Rifleman')
solid((0,0,1.17),(.435,.32,.59),olive,8,1.1,(0,.07))
solid((0,-.19,1.24),(.355,.21,.44),shade,6,.9)
solid((0,.031,.985),(.48,.35,.095),steel,8)
for x in (-.143,0,.143):solid((x,.211,1.18),(.124,.091,.204),sand,4,.92)
rod((0,.09,1.44),(0,.12,1.73),.145,'906c50',.94)
rod((0,.1,1.64),(0,.09,1.81),.185,shade,.76,12)
rod((0,.09,1.807),(0,.09,1.846),.142,olive,.54)
solid((0,.252,1.634),(.25,.062,.08),black,6)
solid((0,.285,1.642),(.2,.012,.044),glass)
for s in (-1,1):
    elbow=(s*.283,.19,1.158)
    hand=(.078,.56 if s<0 else .31,1.345)
    rod((s*.19,.05,1.384),elbow,.103,olive,.78)
    rod(elbow,hand,.078,sand,.74)
    rod(hand,Vector(hand)+Vector((0,.055,.039)),.065,steel)
solid((.08,.38,1.409),(.09,.646,.123),black)
solid((.08,.407,1.304),(.076,.114,.18),steel,rot=(.21,0,0))
rod((.08,.65,1.42),(.08,.953,1.42),.026,black)
rod((.08,.29,1.51),(.08,.46,1.51),.044,steel)
finish();export('infantry/inf_rifleman_v01')
start();part('Masonry')
solid((0,0,2.73),(8,8,5.46),'b89676')
for z in (.22,2.79,5.37):solid((0,0,z),(8.12,8.12,.23),'746d62')
for side in range(4):
    angle=side*pi/2
    def facade(x,d,z,w,depth,h,c):
        solid((x*cos(angle)-d*sin(angle),x*sin(angle)+d*cos(angle),z),(w,depth,h),c,rot=(0,0,angle))
    for x in (-2.53,0,2.53):
        for z in (1.46,4.11):
            if not x and z<2 and side%2==0:
                facade(x,4.02,1.13,1.36,.12,2.26,shade)
                facade(x,4.12,1.73,.84,.07,.54,glass)
                facade(x,4.34,2.4,1.94,.88,.14,steel)
                continue
            facade(x,4.04,z,1.39,.1,1.54,light)
            facade(x,4.11,z,1.22,.06,1.37,'263739')
            facade(x,4.15,z,.064,.04,1.38,sand)
            facade(x,4.15,z+.24,1.22,.04,.064,sand)
            facade(x,4.14,z-.79,1.53,.34,.11,'d6cbb5')
for s in (-1,1):
    solid((s*2.105,0,5.72),(4.28,8.56,.18),'524e48',rot=(0,s*.15,0))
    for j in range(17):solid((s*2.105,j*.51-4.08,5.82),(4.28,.042,.05),steel,rot=(0,s*.15,0))
solid((2,-2.35,6),(.7,.7,1.56),'8f6853')
solid((2,-2.35,6.8),(.84,.84,.15),steel)
finish();export('buildings/bld_row_house_v01')
start();part('Airframe')
rod((0,-2,.99),(0,1.68,1.48),1.02,shade,.9,12)
rod((0,1.66,1.48),(0,3.24,1.04),.93,glass,.47)
rod((0,-1.36,1.26),(0,-6.92,1.83),.56,olive,.16)
solid((0,-6.52,2.15),(.12,1,1.78),olive,4,.49,(0,-.46))
solid((0,-5.42,1.79),(2.72,.51,.095),shade)
for s in (-1,1):
    rod((s*.74,-1.7,2.01),(s*.74,.62,2.04),.39,olive,.83)
    rod((s*.76,-1.87,2),(s*.76,-1.69,2),.29,black)
    rod((s*.72,.43,1),(s*1.24,.62,.21),.07,steel)
    rod((s*1.12,.62,.22),(s*1.35,.62,.22),.22,black)
    solid((s*1.53,-.32,1.3),(1.96,.79,.09),olive)
    rod((s*1.91,-.91,1.02),(s*1.91,.42,1.02),.21,steel)
    rod((s*.72,1.76,1.93),(s*.4,3.22,1.42),.053,olive)
rod((0,-4.9,1.46),(0,-5.1,.17),.062,steel)
rod((-.09,-5.1,.17),(.09,-5.1,.17),.17,black)
rod((0,0,2),(0,0,2.86),.15,steel)
finish();part('Rotor',(0,0,2.86))
for i in range(4):
    a=i*pi/2
    solid((3.35*cos(a),3.35*sin(a),2.86),(6.69,.26,.055),black,rot=(0,0,a))
finish();export('aircraft/air_utility_v01')
start();part('Crown')
for i in range(14):
    a=i*2.4
    z=i*.21-1.68
    r=1.04-.037*i
    x,y=r*cos(a),r*sin(a)
    c=random.choice(['41623d','55744a','647e46','365638'])
    solid((x,y,z+.4),(r*2,r*2,1.39),c,6,.44,(-.26*x,-.26*y))
    solid((x,y,z-.49),(r*2,r*2,.39),c,6,.48,(-.26*x,-.26*y),rot=(pi,0,0))
solid((0,0,.31),(2.43,2.43,4.59),'54753d',8,.12)
finish();export('terrain/ter_crown_v01')
print(stats)
