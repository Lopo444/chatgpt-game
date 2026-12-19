import os,sys,math,random,struct,zlib
import bpy
from mathutils import Vector, Matrix
ROOT, OUT, MODE=sys.argv[sys.argv.index('--')+1:]
os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
def path(*p):return os.path.join(*p)
def flat(name,rgb,rough=.87):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
    n=m.node_tree.nodes.get('Principled BSDF');n.inputs['Base Color'].default_value=(*rgb,1)
    n.inputs['Roughness'].default_value=rough
    n.inputs['Specular IOR Level'].default_value=.27
    return m
def render(prefix):
    bpy.ops.mesh.primitive_plane_add(size=100,location=(0,0,-.006))
    bpy.context.object.data.materials.append(flat('Quiet loading yard reference',(.16,.151,.127),.98))
    def point(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
    scene=bpy.context.scene
    scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=12
    scene.cycles.use_denoising=True
    scene.render.threads_mode='FIXED';scene.render.threads=2
    scene.render.resolution_x=1920;scene.render.resolution_y=1080;scene.render.resolution_percentage=100
    scene.world=bpy.data.worlds.new('Depot reference sky');scene.world.use_nodes=True
    scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.55,.62,.73,1)
    scene.world.node_tree.nodes['Background'].inputs[1].default_value=.69
    bpy.ops.object.light_add(type='SUN',location=(5,9,13))
    sun=bpy.context.object;sun.data.energy=2.45;sun.data.angle=.13;point(sun,(0,0,1))
    bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam
    for view,loc,target,lens in [('eye',(6.8,11.8,1.65),(0,.7,2.65),34),('rts',(11.5,14.5,14.5),(0,0,2.30),43),('detail',(2.8,8.7,1.72),(0,4.0,1.75),39)]:
        cam.location=loc;point(cam,target);cam.data.lens=lens
        scene.render.filepath=path(OUT,prefix+'_'+view+'.png')
        bpy.ops.render.render(write_still=True)
def old():
    bpy.ops.import_scene.gltf(filepath=path(ROOT,'assets','models','buildings','bld_depot_v02.glb'))
    ob=next(o for o in bpy.context.scene.objects if o.type=='MESH')
    m=flat('Existing portable depot vertex paint',(.25,.22,.19),.84)
    attr=ob.data.color_attributes.active_color
    if attr:
        n=m.node_tree.nodes; node=n.new('ShaderNodeVertexColor');node.layer_name=attr.name
        m.node_tree.links.new(node.outputs['Color'],n.get('Principled BSDF').inputs['Base Color'])
    ob.data.materials.clear();ob.data.materials.append(m)
    return ob
def depot_atlas():
    n=1024
    rng=random.Random(360941)
    pix=bytearray(n*n*3)
    samples=[rng.uniform(-1,1) for _ in range(8192)]
    def noise(x,y,step):
        u=x/step;v=y/step;a=int(u);b=int(v);x=u-a;y=v-b
        x=x*x*(3-2*x);y=y*y*(3-2*y)
        q=lambda i,j:samples[((a+i)*67+(b+j)*137)%8192]
        return (1-y)*((1-x)*q(0,0)+x*q(1,0))+y*((1-x)*q(0,1)+x*q(1,1))
    shades=[(88,85,75),(146,138,121),(112,127,117),(130,129,114),
            (81,103,114),(69,76,70),(141,146,135),(143,112,59)]
    columns=[rng.uniform(-1.,1.) for _ in range(1024)]
    for y in range(n):
        for x in range(n):
            lane=x//256+(y//512)*4;u=x%256;v=y%512
            wear=noise(u,v,47)*4+noise(u,v,19)*2.5+noise(u,v,5)*2.0+rng.gauss(0,1.7)
            if lane==1:
                wear+=noise(u,v,97)*5
                if rng.random()<.082:wear-=rng.uniform(2,12)
            if lane in (2,3,5,6):
                wear+=columns[(x+int(2*math.sin(v*.023)))%1024]*(2.65 if lane==2 else 2.1)
                grime=(v/511)**5
                wear+=grime*(-8.+7.*noise(u,v,20))
                if lane==2:
                    wear+=max(0.,noise(u,v*.37,23))*(1+.7*grime)*3.
                    if grime>.72 and rng.random()<.055:wear+=rng.uniform(1,10)
            if lane==7:
                wear+=noise(u,v,25)*5
                if rng.random()<.055:wear-=rng.uniform(3,20)
            offset=(x+y*n)*3;pix[offset:offset+3]=bytes(max(0,min(255,round(c+wear))) for c in shades[lane])
    def pack(t,dat):return struct.pack('>I',len(dat))+t+dat+struct.pack('>I',zlib.crc32(t+dat)&0xffffffff)
    png=b'\x89PNG\r\n\x1a\n'+pack(b'IHDR',struct.pack('>IIBBBBB',n,n,8,2,0,0,0))
    png+=pack(b'IDAT',zlib.compress(b''.join(b'\0'+pix[y*n*3:(y+1)*n*3] for y in range(n)),7))+pack(b'IEND',b'')
    f=path(OUT,'loading_depot_atlas.png')
    with open(f,'wb') as stream:stream.write(png)
    return f
class Mesh:
    def __init__(self):self.vertices=[];self.faces=[];self.uv=[]
    def face(self,vertices,lane,coords=None):
        st=len(self.vertices);self.vertices.extend(vertices);self.faces.append(tuple(range(st,st+len(vertices))))
        col=(lane%4)*.25;row=(1-lane//4)*.5
        coords=coords or [(0,0),(1,0),(1,1),(0,1)]
        self.uv.append([(col+.008+u*.234,row+.013+v*.474) for u,v in coords])
    def box(self,c,d,lane,t=None,bevel=0.):
        # Low-poly chamfered section extruded on the longest relevant axis.
        x,y,z=c;hx,hy,hz=(k*.5 for k in d)
        b=min(bevel,hy*.95,hz*.95)
        if b:
            yz=[(-hy+b,-hz),(-hy,-hz+b),(-hy,hz-b),(-hy+b,hz),(hy-b,hz),(hy,hz-b),(hy,-hz+b),(hy-b,-hz)]
        else:yz=[(-hy,-hz),(-hy,hz),(hy,hz),(hy,-hz)]
        a=[Vector((x-hx,y+dy,z+dz)) for dy,dz in yz]
        bpts=[Vector((x+hx,y+dy,z+dz)) for dy,dz in yz]
        def out(v):return tuple(t@v if t else v)
        cap=[((dy+hy)/(2*hy),(dz+hz)/(2*hz)) for dy,dz in yz]
        self.face([out(q) for q in a],lane,cap)
        self.face([out(q) for q in reversed(bpts)],lane,list(reversed(cap)))
        for i,(y0,z0) in enumerate(yz):
            j=(i+1)%len(yz);y1,z1=yz[j]
            if abs(y0-y1)>abs(z0-z1):u,v=(y0+hy)/(2*hy),(y1+hy)/(2*hy)
            else:u,v=(z0+hz)/(2*hz),(z1+hz)/(2*hz)
            self.face([out(a[i]),out(bpts[i]),out(bpts[j]),out(a[j])],lane,[(0,u),(1,u),(1,v),(0,v)])
    def panel(self,coordinates,lane,transform,uvs=None):
        self.face([tuple(transform@Vector(v)) for v in coordinates],lane,uvs)
    def ob(self,material):
        data=bpy.data.meshes.new('RuralDepot')
        data.from_pydata(self.vertices,[],self.faces);data.update()
        uv=data.uv_layers.new()
        for i,p in enumerate(data.polygons):
            for j,li in enumerate(p.loop_indices):uv.data[li].uv=self.uv[i][j]
        tor=bpy.data.objects.new('RuralDepot',data);bpy.context.collection.objects.link(tor)
        data.materials.append(material)
        return tor
def transplant(g):
    source=path(ROOT,'assets','source','blender','buildings','bld_depot_v02.blend')
    with bpy.data.libraries.load(source,link=False) as (objects_in,objects_out):
        objects_out.objects=['Warehouse']
    old_data=objects_out.objects[0]
    assert old_data and old_data.type=='MESH'
    mesh=old_data.data
    coords=[v.co for v in mesh.vertices]
    parent=list(range(len(coords)))
    def root(x):
        while x!=parent[x]:
            parent[x]=parent[parent[x]];x=parent[x]
        return x
    for p in mesh.polygons:
        a=p.vertices[0]
        for b in p.vertices[1:]:parent[root(b)]=root(a)
    groups={}
    for p in mesh.polygons:groups.setdefault(root(p.vertices[0]),[]).append(p)
    color=mesh.color_attributes.active_color
    keep=0
    for faces in groups.values():
        pp=[coords[i] for p in faces for i in p.vertices]
        lo=Vector(tuple(min(v[i] for v in pp) for i in range(3)));hi=Vector(tuple(max(v[i] for v in pp) for i in range(3)))
        d=hi-lo;c=(lo+hi)*.5
        if d.x>7.80 and d.y>7.80 and d.z>5.0:
            continue # remove solid box only; restore non-bay outside skins below
        if abs(c.y)>4.20 and 3.7<d.x<4.15 and d.y>.60 and .09<d.z<.19 and 3.25<c.z<3.44:
            continue # retire the old unsupported bay canopy; the new rail has wall plates
        if abs(c.y)>3.92 and abs(c.x)<2.01 and lo.z<3.22:
            if d.x<.18 and hi.z>4.9:
                g.box((c.x,c.y,(hi.z+3.63)*.5),(d.x,d.y,hi.z-3.63),6)
            if d.x>7.70 and d.z<.25:
                # retain the two ends of the stock horizontal cladding girts
                for side in (-1,1):g.box((side*2.97,c.y,c.z),(2.02,d.y,d.z),5)
            continue # all old attached bay furniture, replaced at both openings
        axis=0 if abs(c.x)>abs(c.y) else 1
        outward=[0.,0.,0.];outward[axis]=1. if c[axis]>0 else -1.
        direction=Vector(outward)
        pane=(d[axis]<.064 and d[1-axis]<.51 and lo.z>3.72 and hi.z<4.79 and abs(c[axis])>4.)
        roof_crease=(c.z>5.55 and min(d.x,d.y)<.062 and max(d.x,d.y)>3.60)
        window_frame=(abs(c[axis])>3.97 and 1.47<d[1-axis]<1.68 and 3.63<lo.z<4.30 and hi.z<4.87)
        girt=(abs(c[axis])>3.93 and d[1-axis]>8.04 and d.z<.20)
        if hi.z>5.25 and 1.44<lo.z<1.64 and d.x<.076 and d.y<.076:
            # Replace concealed backs/caps of repeated siding ribs by two
            # visible folded faces without moving the exterior ridge.
            side=Vector((-direction.y,direction.x,0))
            foot=c.copy();foot[axis]=outward[axis]*3.99;foot.z=lo.z
            crown=foot+direction*(abs(c[axis])-3.99+d[axis]*.5)
            rising=Vector((0,0,hi.z-lo.z))
            left=foot-side*d[1-axis]*.5;right=foot+side*d[1-axis]*.5
            g.face([tuple(q) for q in (left,crown,crown+rising,left+rising)],6)
            g.face([tuple(q) for q in (crown,right,right+rising,crown+rising)],6)
            keep+=1
            continue
        a=color.data[faces[0].loop_indices[0]].color_srgb if color else (.44,.44,.4,1)
        if pane:lane=4
        elif window_frame:lane=5
        elif a[2]>a[0]*1.06 or (a[2]>.27 and a[0]<.35 and hi.z<4.9):lane=5
        elif sum(a[:3])/3<.30:lane=5
        elif sum(a[:3])/3>.59:lane=6
        else:lane=3
        for face in faces:
            if pane and face.normal.dot(direction)<.6:continue
            if roof_crease and face.normal.z<.6:continue
            vertices=[coords[i].copy() for i in face.vertices]
            if girt:
                for v in vertices:v[1-axis]=max(-3.982,min(3.982,v[1-axis]))
            n=face.normal
            axes=(0,1) if abs(n.z)>.60 else ((0,2) if abs(n.y)>.50 else (1,2))
            mn=[min(v[k] for v in vertices) for k in axes]; mx=[max(v[k] for v in vertices) for k in axes]
            uv=[tuple(.15+.70*(v[k]-mn[i])/max(.001,mx[i]-mn[i]) for i,k in enumerate(axes)) for v in vertices]
            g.face([tuple(v) for v in vertices],lane,uv)
        keep+=1
    print('PRESERVED_DONOR_PARTS',keep,flush=True)
    bpy.data.objects.remove(old_data,do_unlink=True)
def authored():
    g=Mesh()
    transplant(g)
    def wall(xa,xb,za,zb,t):
        # Outward sheet on the old y=3.99 plane. Corner pieces only meet at an edge.
        if xb>xa and zb>za:
            points=[(xb,3.99,za),(xa,3.99,za),(xa,3.99,zb),(xb,3.99,zb)]
            uv=[((x+4)/8.,z/5.32) for x,y,z in points]
            g.panel(points,3,t,uv)
    for side in range(4):
        t=Matrix.Rotation(side*math.pi/2,3,'Z')
        if side%2:
            wall(-3.99,3.99,0,5.32,t)
            continue
        wall(-3.99,-1.77,0,3.21,t)
        wall(1.77,3.99,0,3.21,t)
        wall(-3.99,3.99,3.21,5.32,t)
        def b(c,d,lane,ch=0.):
            g.box(c,d,lane,t,ch)
        # Tight controlled recess in the cladding. Its solid door remains visibly closed.
        for side_sign in (-1,1):
            b((side_sign*1.775,3.902,1.641),(.160,.314,3.158),0,.021)
            b((side_sign*1.677,3.741,1.637),(.085,.087,3.094),5)
            b((side_sign*1.859,4.039,.597),(.112,.107,1.16),5,.012)
            b((side_sign*1.862,4.101,.604),(.104,.026,.74),7,.005)
            b((side_sign*1.84,4.141,.271),(.19,.154,.16),0,.02)
        b((0,3.868,3.174),(3.645,.30,.17),0,.015)
        for sign in (-1,1):
            cx=sign*.828
            b((cx,3.663,1.647),(1.644,.086,2.993),2)
            for i in range(5):
                x=cx+(i-2)*.294
                b((x,3.710,1.646),(.282,.036,2.835),2)
            for x in (cx-.786,cx+.786):
                b((x,3.739,1.642),(.083,.042,2.946),5)
            for z in (.235,1.97,3.046):
                b((cx,3.738,z),(1.641,.062,.073),5)
            for x in (cx-.570,cx+.570):
                b((x,3.796,3.191),(.094,.105,.289),0,.009)
                b((x,3.899,3.338),(.162,.172,.096),6)
        b((0,3.725,.126),(3.338,.088,.038),0)
        # Track can carry the two opposing leaves against the unchanged frontage.
        b((0,4.057,3.412),(6.750,.238,.129),5)
        b((0,4.132,3.345),(6.710,.093,.035),0)
        b((0,4.115,3.502),(6.772,.183,.045),6)
        for x in (-3.32,-2.21,-1.12,0.,1.12,2.21,3.32):
            b((x,3.976,3.399),(.094,.192,.109),0)
        for x in (-3.314,3.314):
            b((x,4.15,3.355),(.066,.171,.143),0)
        # Center clasp visibly joins the two leaves; not a functional door.
        b((0,3.778,1.192),(.187,.066,.101),0)
        b((.006,3.820,1.198),(.060,.045,.053),6)
        for x in (-.135,.135):
            b((x,3.773,1.116),(.042,.086,.21),5)
        # Full-width shallow threshold/dock nose with a lower dark bumper line.
        b((0,4.333,.092),(3.786,.824,.18),1,.028)
        b((0,4.700,.122),(3.688,.102,.109),1,.009)
        b((0,4.719,.091),(3.66,.053,.035),0)
    material=flat('Loading depot: shared steel, concrete and paint atlas',(.27,.26,.22),.84)
    nodes=material.node_tree.nodes; im=nodes.new('ShaderNodeTexImage')
    im.image=bpy.data.images.load(depot_atlas());im.image.pack()
    material.node_tree.links.new(im.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
    return g.ob(material)
if MODE=='baseline':
    old()
    render('depot_before')

else:
    made=authored()
    if MODE=='authored':
        bpy.ops.object.select_all(action='DESELECT');made.select_set(True);bpy.context.view_layer.objects.active=made
        print('DEPOT_TRIANGLES',sum(len(p.vertices)-2 for p in made.data.polygons),flush=True)
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=path(ROOT,'assets','source','blender','buildings','bld_depot_loading_bay_v01.blend'),compress=True)
        bpy.ops.export_scene.gltf(filepath=path(ROOT,'assets','models','buildings','bld_depot_loading_bay_v01.glb'),use_selection=True,export_format='GLB',export_yup=True)
    render('depot_final')
