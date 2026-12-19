import bpy, sys, math, random
import numpy as np
from pathlib import Path
root, audit = map(Path,sys.argv[sys.argv.index('--')+1:])
dst=root/'assets/models/buildings'
source=root/'assets/source/blender/buildings'
stem='bld_implement_shed_v01'
bpy.ops.wm.read_factory_settings(use_empty=True)
audit.mkdir(parents=True, exist_ok=True)
bpy.context.preferences.filepaths.save_version=0
bpy.context.scene.unit_settings.system='METRIC'
atlas=bpy.data.images.new('implement_shed_atlas', width=1024,height=1024,alpha=False)
data=np.ones((1024,1024,4),dtype=np.float32)
for i,n in enumerate(['barn_wood_color.jpg','barn_iron_color.jpg','brick_color.jpg']):
    im=bpy.data.images.load(str(root/'assets/textures/field_materials'/n))
    im.scale(512,512)
    cell=np.empty(512*512*4,dtype=np.float32)
    im.pixels.foreach_get(cell)
    x,y=512*(i%2),512*(i//2)
    data[y:y+512,x:x+512,:]=cell.reshape(512,512,4)
    bpy.data.images.remove(im)
data[512:,512:,:3]=(.28,.26,.22)
atlas.pixels.foreach_set(data.ravel())
atlas.filepath_raw=str(audit/(stem+'_atlas.png'))
atlas.file_format='PNG'
atlas.save()
atlas.pack()
p=[]; fs=[]; us=[]; cs=[]
rng=random.Random(416)
def face(points,t,shade, uv=None):
    fs.append(list(range(len(p),len(p)+len(points))))
    p.extend(points)
    x,y=.5*(t%2),.5*(t//2)
    uv=uv or [(0,0),(1,0),(1,1),(0,1)]
    us.extend([(x+.013+.474*a,y+.013+.474*b) for a,b in uv])
    cs.extend([(shade,shade*(1.015 if t==1 else .985),shade*(1.03 if t==1 else .94),1.)]*len(points))
def box(x,y,z,w,h,d,t,c, skip_back=False):
    a,b=x-w/2,x+w/2; k,l=y-h/2,y+h/2; m,n=z-d/2,z+d/2
    pts=[(a,k,m),(b,k,m),(b,l,m),(a,l,m),(a,k,n),(b,k,n),(b,l,n),(a,l,n)]
    for ix,inds in enumerate([(0,3,2,1),(4,5,6,7),(0,4,7,3),(1,2,6,5),(3,7,6,2),(0,1,5,4)]):
        if skip_back and ix==0: continue
        dx=rng.randrange(6)*.13
        face([pts[i] for i in inds],t,c,[(dx,.08),(dx+.17,.08),(dx+.17,.92),(dx,.92)])
# Envelope 10 x 8 m, pad grounded across nominal/cropped lots. Blender mesh is authored
# with project coordinates, then rotated into Blender Z-up before glTF export.
wid,dep=4.91,3.91
ridge=1.46
def eave(z):
    slope=(z+4.07)/(ridge+4.07) if z<=ridge else (4.07-z)/(4.07-ridge)
    return (4.68 if z<=ridge else 4.79)+max(0.,slope)*(0.656 if z<=ridge else 0.546)
def footing(x0,z0,x1,z1):
    count=math.ceil(math.hypot(x1-x0,z1-z0)/1.75)
    low,high=-.59,.50
    for i in range(count):
        a,b=i/count,(i+1)/count
        x,z=x0+(x1-x0)*a,z0+(z1-z0)*a
        q,r=x0+(x1-x0)*b,z0+(z1-z0)*b
        uvw=math.hypot(q-x,r-z)/1.88
        u=rng.uniform(.00,max(.00,1.-uvw))
        face([(x,low,z),(q,low,r),(q,high,r),(x,high,z)],2,.83,
            [(u,.02),(u+uvw,.02),(u+uvw,.60),(u,.60)])
for a,b,c,d in [(-4.92,3.92,4.92,3.92),(4.92,-3.92,-4.92,-3.92),
                (-4.92,-3.92,-4.92,3.92),(4.92,3.92,4.92,-3.92)]:
    footing(a,b,c,d)
def wall(x0,z0,x1,z1,count,reverse=False,front=False):
    for i in range(count):
        u,v=i/count,(i+1)/count
        a,b=x0+(x1-x0)*u,x0+(x1-x0)*v
        k,l=z0+(z1-z0)*u,z0+(z1-z0)*v
        uvx=rng.uniform(.01,.78)
        pts=[(a,.48,k),(b,.48,l),(b,eave(l),l),(a,eave(k),k)]
        if reverse: pts.reverse()
        face(pts,0,rng.uniform(.77,.99),[(uvx,.03),(uvx+.16,.03),(uvx+.16,.98),(uvx,.98)])
        if i%2==0:
            xx=x0+(x1-x0)*u; zz=z0+(z1-z0)*u
            if front and (-2.16<xx<2.16 or 2.60<xx<4.33): continue
            yy=eave(zz)
            box(xx,(yy+.5)/2,zz,.075 if x0!=x1 else .065,yy-.5,.075,0,.55)
wall(-wid,dep,wid,dep,46,front=True)
wall(wid,-dep,-wid,-dep,45)
wall(-wid,-dep,-wid,dep,31)
wall(wid,dep,wid,-dep,31)
# Two shut sliding leaves straight on the central original doorway; single narrow
# closed utility bay on the right. Rails and hanger straps read separately.
for x,w,ht in [(-1.02,2.02,3.45),(1.02,2.02,3.45),(3.46,1.56,2.74)]:
    base=.10
    box(x,base+ht/2,3.94,w,ht,.085,0,.57 if x>3 else .70,True)
    for i in range(1,int(w/.105)):
        xx=x-w*.5+w*i/int(w/.105)
        box(xx,base+ht*.5,3.988,.018,ht-.035,.012,0,.43,True)
    for z in [base+.18,base+ht-.211]:
        box(x,z,4.003,w-.06,.115,.03,0,.49,True)
    for a in [-.31,.31]:
        xx=x+w*a
        box(xx,base+ht+.063,4.005,.086,.40,.031,1,.34,True)
        box(xx,base+ht+.235,4.026,.125,.089,.025,1,.57,True)
    ax=x+(-.34 if x>=0 else .34)*w
    box(ax,1.28,4.04,.24,.078,.033,1,.47,True)
for x,y,w in [(0,3.92,8.18),(3.45,3.12,2.14)]:
    box(x,y,4.025,w,.083,.047,1,.46,True)
# Grounded low sill apron stays inside the same collider datum; no terrain-height dependent stairs.
box(0,-.24,3.94,4.49,.71,.22,3,.80)
box(3.46,-.24,3.94,1.91,.71,.22,3,.72)
for x in [-4.82,-2.26,2.20,4.78]:
    box(x,2.66,3.954,.15,4.39,.12,0,.53,True)
# Sloped corrugated roof with thin standing seams, a clean nose and no sawtooth.
for j in range(43):
    x0=-5.07+j*10.14/43; x1=-5.07+(j+1)*10.14/43
    tone=rng.uniform(.74,.96)
    for z0,z1 in [(-4.07,ridge),(ridge,4.07)]:
        # Corrugated lengths share continuous downslope UVs across the offset
        # ridge. Repeat only along the width across whole groups of metal pans.
        u0,u1=(j%10)/10,((j%10)+1)/10
        v0,v1=(z0+4.07)/8.14,(z1+4.07)/8.14
        face([(x0,eave(z0)+.145,z0),(x0,eave(z1)+.145,z1),(x1,eave(z1)+.145,z1),(x1,eave(z0)+.145,z0)],
             1,tone,[(u0,v0),(u0,v1),(u1,v1),(u1,v0)])
        face([(x0,eave(z0)+.148,z0),(x0,eave(z1)+.148,z1),(x0+.025,eave(z1)+.168,z1),(x0+.025,eave(z0)+.168,z0)],
             1,.57,[(u0,v0),(u0,v1),(u0+.008,v1),(u0+.008,v0)])
for z in [-4.05,4.05]:
    box(0,eave(z)+.031,z,10.14,.18,.10,1,.67)
# Blender Z-up, Godot +Z is forward facade after export.
mesh=bpy.data.meshes.new('ImplementShedSurface')
mesh.from_pydata([(x,-z,y) for x,y,z in p],[],fs)
mesh.update()
uv=mesh.uv_layers.new(name='AtlasUV')
vc=mesh.color_attributes.new(name='Tint',type='FLOAT_COLOR',domain='CORNER')
for i,u in enumerate(us): uv.data[i].uv=u
for i,c in enumerate(cs): vc.data[i].color=c
mesh.color_attributes.active_color=vc
obj=bpy.data.objects.new('ImplementShed',mesh)
bpy.context.collection.objects.link(obj)
mat=bpy.data.materials.new('Implement Shed | Shared Opaque Atlas')
mat.use_nodes=True
nt=mat.node_tree
bs=nt.nodes.get('Principled BSDF')
bs.inputs['Roughness'].default_value=.88
tex=nt.nodes.new('ShaderNodeTexImage');tex.image=atlas
nt.links.new(tex.outputs['Color'],bs.inputs['Base Color'])
mesh.materials.append(mat)
bpy.context.view_layer.objects.active=obj
obj.select_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(source/(stem+'.blend')))
bpy.ops.export_scene.gltf(filepath=str(dst/(stem+'.glb')),export_format='GLB',
    use_selection=True,export_materials='EXPORT',export_normals=True,export_all_vertex_colors=True,export_vertex_color='ACTIVE')
print('SHED triangles',sum(len(f)-2 for f in fs),flush=True)
