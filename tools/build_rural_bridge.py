import bpy, math, os, random, struct, sys, zlib
from mathutils import Vector
ROOT, OUT, MODE,*options=sys.argv[sys.argv.index('--')+1:]
os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
def path(*v):return os.path.join(*v)
def atlas():
    n=1024;rng=random.Random(150912)
    pix=bytearray(n*n*3)
    scan=None
    if options:
        source=bpy.data.images.load(options[0])
        source.scale(512,512)
        rgb=list(source.pixels)
        scan=[(.29*rgb[i]+.57*rgb[i+1]+.14*rgb[i+2])*255 for i in range(0,len(rgb),4)]
        mean=sum(scan)/len(scan)
        bpy.data.images.remove(source)
    noise_bank=[rng.uniform(-1,1) for i in range(8192)]
    def noise(x,y,step):
        fx,fy=x/step,y/step;i,j=int(fx),int(fy);u,v=fx-i,fy-j
        u=u*u*(3-2*u);v=v*v*(3-2*v)
        c=[noise_bank[((i+k)*67+(j+l)*137)%8192] for k,l in ((0,0),(1,0),(0,1),(1,1))]
        return (1-v)*((1-u)*c[0]+u*c[1])+v*((1-u)*c[2]+u*c[3])
    # Atlas quadrants: deck aggregate, bonded masonry, limestone coping, dark runoff/iron.
    for y in range(n):
        for x in range(n):
            lane=(x//512)+2*(y//512);u=x%512;v=y%512
            grain=rng.gauss(0,2.4)
            streak=1.9*noise(u,v,7)+4.0*noise(u,v,49)+3.1*noise(u,v,22)
            if lane==0:
                base=(75,75,71);delta=streak*.68+grain*1.34+noise(u,v,116)*2.4
                if rng.random()<.16:delta+=rng.uniform(-8,12)
            elif lane==1:
                row=int(v/128); stagger=[30,66,14,81][row]
                a=u+stagger+2.1*math.sin(v*.13)+.6*noise(u,v,8)
                wy=v%128+1.6*math.sin(u*.074)
                idx=int(a/94)
                j=min(a%94,94-a%94,wy,128-wy)
                mortar=max(0.,min(1.,(5.-j)/3.))
                tint=8*noise_bank[(idx+row*23)%8192]
                base=(128,121,105)
                delta=streak+grain+tint-20*mortar+2.3*noise(u,v,2)
                if scan:
                    base=(121,115,105);delta=(scan[(511-v)*512+u]-mean)*1.62+streak*.34+grain*.34
            elif lane==2:
                base=(143,134,115);delta=streak*1.05+grain+noise(u,v,104)*3.8
                if rng.random()<.022:delta-=rng.uniform(5,17)
            else:
                base=(75,73,62);delta=streak*1.23+grain
                for pin in (77,439):
                    if (u-pin)**2+(v-264)**2<6**2:delta-=12
            i=(x+y*n)*3;pix[i:i+3]=bytes(max(0,min(255,round(vv+delta))) for vv in base)
    def chunk(t,data):return struct.pack('>I',len(data))+t+data+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
    img=path(OUT,'rural_bridge_atlas.png')
    raw=b''.join(b'\0'+pix[y*n*3:(y+1)*n*3] for y in range(n))
    with open(img,'wb') as f:f.write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',n,n,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,6))+chunk(b'IEND',b''))
    return img
def mat(name,c,rough,texture=None):
    m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
    nt=m.node_tree;bs=nt.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*c,1);bs.inputs['Roughness'].default_value=rough
    bs.inputs['Specular IOR Level'].default_value=.27
    if texture:
        tx=nt.nodes.new('ShaderNodeTexImage');tx.image=bpy.data.images.load(texture);tx.image.pack();nt.links.new(tx.outputs[0],bs.inputs['Base Color'])
    return m
class Mesh:
    def __init__(self):self.v=[];self.f=[];self.uv=[]
    def face(self,pts,lane,coords=None):
        start=len(self.v);self.v.extend(pts);self.f.append(tuple(range(start,start+len(pts))))
        off_x=(lane%2)*.5;off_y=(1-lane//2)*.5
        c=coords if coords else [(0,0),(1,0),(1,1),(0,1)]
        self.uv.append([(off_x+.014+.472*u,off_y+.014+.472*v) for u,v in c])
    def box(self,c,s,lane,bevel=0,side=None,rise=0.):
        # Profile extruded in X with chamfered cross-section, exact outside deck bounds.
        x,y,z=c; half_x,hy,hz=(k*.5 for k in s);d=min(bevel,hy*.9,hz*.9)
        if d>0:
            yz=[(-hy+d,-hz),(-hy,-hz+d),(-hy,hz-d),(-hy+d,hz),(hy-d,hz),(hy,hz-d),(hy,-hz+d),(hy-d,-hz)]
        else:yz=[(-hy,-hz),(-hy,hz),(hy,hz),(hy,-hz)]
        left=[(x-half_x,y+a,z+b-rise*.5) for a,b in yz]; right=[(x+half_x,y+a,z+b+rise*.5) for a,b in yz]
        def cap(vertices):
            return [((p[1]-y)/(2*hy)+.5,(p[2]-z)/(2*hz)+.5) for p in vertices]
        b=list(reversed(right));self.face(left,lane,cap(left));self.face(b,lane,cap(b))
        for i,(dy,dz) in enumerate(yz):
            j=(i+1)%len(yz);dy2,dz2=yz[j]
            flag=side if side is not None and dy>=hy*.95 and dy2>=hy*.95 else lane
            if abs(dy-dy2)>abs(dz-dz2):
                v0=(dy+hy)/(2*hy);v1=(dy2+hy)/(2*hy)
            else:v0=(dz+hz)/(2*hz);v1=(dz2+hz)/(2*hz)
            self.face([left[i],right[i],right[j],left[j]],flag,[(0,v0),(1,v0),(1,v1),(0,v1)])
    def obj(self,name,material):
        me=bpy.data.meshes.new(name);me.from_pydata(self.v,[],self.f);me.update()
        uv=me.uv_layers.new()
        for i,poly in enumerate(me.polygons):
            for j,loop in enumerate(poly.loop_indices):uv.data[loop].uv=self.uv[i][j]
        ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob)
        me.materials.append(material);return ob
def authored():
    g=Mesh()
    # ASF wearing course: one uninterrupted plane height, sections only split
    # for metre-scale repeats. No overlay z-fighting; narrow seam strips are inlaid.
    edges=[-12,-8,-4,0,4,8,12]
    for i,(a,b) in enumerate(zip(edges[:-1],edges[1:])):
        aa=a+.009 if i else a
        bb=b-.009 if i<len(edges)-2 else b
        uv=[(0,0),(1,0),(1,1),(0,1)] if i%2==0 else [(1,0),(0,0),(0,1),(1,1)]
        g.face([(aa,-3.5,.35),(bb,-3.5,.35),(bb,3.5,.35),(aa,3.5,.35)],0,uv)
        if i<len(edges)-2:
            g.face([(b-.009,-3.50,.35),(b+.009,-3.50,.35),(b+.009,3.50,.35),(b-.009,3.50,.35)],3,[(.08,.13),(.11,.13),(.11,.89),(.08,.89)])
    # Fascia carries a low curb/edge coping rather than collisionless tall rail.
    for s in [-1,1]:
        outer=3.476*s
        yb=-.35;yt=.35
        side_seams=list(range(-12,13,2))
        for a,b in zip(side_seams[:-1],side_seams[1:]):
            pts=[(a,outer,yb),(b,outer,yb),(b,outer,yt),(a,outer,yt)]
            uv=[(0,.34),(1,.34),(1,.674),(0,.674)]
            if s==1:pts.reverse();uv.reverse()
            g.face(pts,1,uv)
        # A shallow lower stone stringcourse supports the deck-edge coping.
        for a,b in zip(edges[:-1],edges[1:]):
            g.box(((a+b)*.5,s*3.371,.207),(b-a,.258,.249),1,.014)
        curb_slots=[(-11.68,-5.75),(-5.57,-.09),(.09,5.57),(5.75,11.68)]
        for a,b in curb_slots:
            n=max(1,math.ceil((b-a)/1.72))
            for div in range(n):
                lo=a+(b-a)*div/n;hi=a+(b-a)*(div+1)/n
                g.box(((lo+hi)*.5,s*3.389,.43),(hi-lo-.012,.222,.20),2,.024)
        for d in (-5.66,0,5.66):
            # Dark cast scupper slot, set below the coping and flush to the outer stone.
            plate=[(d-.09,s*3.5,.356),(d+.09,s*3.5,.356),(d+.09,s*3.5,.418),(d-.09,s*3.5,.418)]
            g.face(list(reversed(plate)) if s>0 else plate,3)
            g.box((d,s*3.268,.358),(.164,.12,.016),3,.005)
        # Masonry cheek/abutment support on the two approaches; keep the center waterway open.
        for xsgn in (-1,1):
            # Entire structure is between original end faces. Faces below deck are visual only.
            for xstart,xend,dip in ((6.58,7.52,1.16),(7.52,9.38,1.61),(9.38,11.99,1.92)):
                amid=(xstart+xend)*.5*xsgn
                g.box((amid,s*2.24,-.16-dip*.5),(xend-xstart,2.38,dip),1)
                # Low shoulder stones at each foot tie into the sloping approach.
            x=xsgn*11.82
            g.box((x,s*3.372,.406),(.34,.247,.125),2,.029,rise=-xsgn*.108)
    # End fascias have the same exact 24 m span as the old visual.
    for x in (-12,12):
        pts=[(x,-3.5,-.35),(x,3.5,-.35),(x,3.5,.35),(x,-3.5,.35)]
        if x<0:pts.reverse()
        g.face(pts,1)
    for a,b in zip(edges[:-1],edges[1:]):
        g.face([(a,-3.5,-.35),(a,3.5,-.35),(b,3.5,-.35),(b,-3.5,-.35)],1)
    return g.obj('RuralBridge',mat('Original road aggregate and masonry atlas',(.29,.27,.22),.88,atlas()))
def box(name,center,dimensions,material,tilt=0.):
    bpy.ops.mesh.primitive_cube_add(size=1,location=center);ob=bpy.context.object
    ob.name=name;ob.dimensions=dimensions;ob.rotation_euler.y=tilt;ob.data.materials.append(material)
    return ob
def env():
    earth=mat('Illustrative grass banks',(.107,.138,.081),.97)
    road=mat('Illustrative road approach',(.117,.111,.101),.92)
    water=mat('Illustrative quiet river',(.075,.15,.165),.27)
    box('Left approach bank',(-20,0,-.37),(28.8,74,.56),earth)
    box('Right approach bank',(20,0,-.37),(28.8,74,.56),earth)
    box('River surface',(0,0,-.83),(120,200,.06),water)
    for side in (-1,1):
        box('Approach surface, unchanged in both views',(side*18.5,0,.09),(13.,6.9,.11),road,side*.030)
    # Low subdued edge rocks give depth without hiding the bridge model.
    rng=random.Random(301)
    stone=mat('Context bank stone',(.19,.175,.145),.92)
    for k in range(36):
        x=rng.uniform(5.9,6.65)*(-1 if k%2 else 1);y=rng.uniform(-34,34);z=-rng.uniform(.1,.3)
        if abs(y)<4.5:continue
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=1,location=(x,y,z))
        ob=bpy.context.object;ob.scale=(rng.uniform(.17,.43),rng.uniform(.10,.38),rng.uniform(.17,.48))
        ob.rotation_euler.z=rng.random()*math.pi;ob.data.materials.append(stone)
def render(label):
    def point(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
    env()
    sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=13;sc.cycles.use_denoising=True
    sc.render.threads_mode='FIXED';sc.render.threads=2;sc.render.resolution_x=1920;sc.render.resolution_y=1080
    sc.world=bpy.data.worlds.new('Neutral outdoor reference');sc.world.use_nodes=True
    sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.54,.61,.69,1)
    sc.world.node_tree.nodes['Background'].inputs[1].default_value=.58
    bpy.ops.object.light_add(type='SUN',location=(7,-9,13));sun=bpy.context.object;sun.data.energy=2.5;sun.data.angle=.12;point(sun,(0,0,0))
    bpy.ops.object.camera_add();cam=bpy.context.object;sc.camera=cam
    for name,pos,target,lens in [('eye',(15,-5,1.65),(0,0,.40),33),('rts',(19,-21,19),(0,0,-.25),42),('detail',(9,-7.2,1.30),(1.8,-3.3,.19),42)]:
        cam.location=pos;point(cam,target);cam.data.lens=lens;sc.render.filepath=path(OUT,label+'_'+name+'.png')
        bpy.ops.render.render(write_still=True)
if MODE=='baseline':
    box('Old plain bridge slab',(0,0,0),(24,7,.70),mat('Existing plain slab',(.32,.30,.27),.88));render('bridge_before')
else:
    ob=authored()
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
    print('BRIDGE_TRIANGLES',sum(len(p.vertices)-2 for p in ob.data.polygons),flush=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=path(ROOT,'assets','source','blender','terrain','ter_rural_bridge_v01.blend'),compress=True)
    bpy.ops.export_scene.gltf(filepath=path(ROOT,'assets','models','terrain','ter_rural_bridge_v01.glb'),use_selection=True,export_format='GLB',export_yup=True)
    render('bridge_final')
