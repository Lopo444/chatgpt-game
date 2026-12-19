"""Author a portable small-town service works exterior in background Blender."""
import bpy,bmesh,math,os,random,struct,sys,zlib
from mathutils import Vector
ROOT,OUT=sys.argv[sys.argv.index('--')+1:]
def path(*p):return os.path.join(*p)
bpy.ops.wm.read_factory_settings(use_empty=True)

BOXES={
    'concrete':(0,0,512,512),'sheet':(0,512,512,512),'brick':(512,0,256,512),
    'shutter':(768,0,256,512),'trim':(512,512,256,256),'glass':(768,512,256,256),
    'paint':(512,768,256,256),'hard':(768,768,256,256),
}
def packed_atlas():
    n=1024;p=bytearray(n*n*3);rng=random.Random(492341)
    picks=[rng.uniform(-1.,1.) for _ in range(8192)]
    def noise(u,v,f):
        u/=f;v/=f;a=int(u);b=int(v);x=u-a;y=v-b
        x=x*x*(3-2*x);y=y*y*(3-2*y)
        q=lambda i,j:picks[((a+i)*71+(b+j)*231)%8192]
        return (1-y)*((1-x)*q(0,0)+x*q(1,0))+y*((1-x)*q(0,1)+x*q(1,1))
    def source(rel):
        a=bpy.data.images.load(path(ROOT,*rel.split('/')));a.colorspace_settings.name='Non-Color'
        p=list(a.pixels[:]);w,h=a.size;bpy.data.images.remove(a)
        return p,w,h
    sources={
        'concrete':source('tools/art_sources/concrete_debris_swatch.jpg'),
        'sheet':source('assets/textures/field_materials/barn_iron_color.jpg'),
        'brick':source('tools/art_sources/field_house_mixed_brick_swatch.jpg'),
    }
    palette={'trim':(141,130,111),'glass':(72,93,100),'paint':(113,112,100),
             'hard':(74,77,74),'shutter':(92,111,111)}
    for name,(u,v,w,h) in BOXES.items():
        for y in range(h):
            for x in range(w):
                ux=max(0,min(1,(x-9)/(w-19)));vy=max(0,min(1,(y-9)/(h-19)))
                age=noise(ux*500,vy*500,93)*7+noise(ux*500,vy*500,28)*3+rng.uniform(-2,2)
                if name in sources:
                    pixels,iw,ih=sources[name]
                    ix=(round((1-vy)*(ih-1))*iw+round(ux*(iw-1)))*4
                    vals=[pixels[ix+i]*255 for i in range(3)];luma=sum(vals)/3.
                    if name=='concrete':
                        t=.22
                        vals=[a*t+c+age for a,c in zip(vals,(112,108,99))]
                    elif name=='sheet':
                        fade=.65+.11*noise(ux*450,vy*450,53.)
                        vals=[fade*(a*.29+luma*.71)+c+age*.47 for a,c in zip(vals,(44,49,51))]
                    else:
                        limit=max(0.,min(.68,(luma-122)/111.))
                        vals=[a*(.72-limit*.25)+limit*b*.25+c+age*.64
                              for a,b,c in zip(vals,(126,100,81),(25,16,10))]
                else:
                    vals=palette[name]
                    if name=='shutter':
                        r=(vy*21.)%1.
                        age+=1.9*math.sin(ux*120.)*noise(ux*250,vy*100,6.)
                        age+=-8.4 if r<.084 else 3.1 if r>.84 else 0.
                        age-=6.*vy**5
                    if name=='glass':age=13.*(1-vy)+3*noise(ux*300,vy*300,47.)
                    if name in ('hard','paint') and rng.random()<.045:age-=rng.uniform(1,16)
                    vals=[c+age for c in vals]
                k=((v+y)*n+u+x)*3;p[k:k+3]=bytes(round(max(0,min(255,c))) for c in vals)
    def chunk(t,d):return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
    raw=zlib.compress(b''.join(b'\0'+p[y*n*3:(y+1)*n*3] for y in range(n)),7)
    f=path(OUT,'service_works_atlas.png')
    with open(f,'wb') as o:o.write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',n,n,8,2,0,0,0))+chunk(b'IDAT',raw)+chunk(b'IEND',b''))
    m=bpy.data.materials.new('Town works: shared concrete, steel and glazing')
    m.use_nodes=True;m.use_backface_culling=True
    nt=m.node_tree;bs=nt.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.85
    t=nt.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(f);t.image.pack()
    nt.links.new(t.outputs['Color'],bs.inputs['Base Color'])
    return m



def clip(poly,distance):
    if not poly:return []
    out=[]
    for a,b in zip(poly[-1:]+poly[:-1],poly):
        u=distance(a);v=distance(b)
        if (u>=0)!=(v>=0):out.append(tuple(x+(y-x)*u/(u-v) for x,y in zip(a,b)))
        if v>=0:out.append(b)
    return out

class Shell:
    def __init__(self):self.p=[];self.f=[];self.uv=[]
    def face(self,p,lane,normal=None,uv=None):
        p=list(map(Vector,p))
        if len(p)<3:return
        # Clip-generated polygons can contain redundant points at a tile edge.
        keep=[]
        for i,q in enumerate(p):
            if not keep or (q-p[keep[-1]]).length_squared>1e-10:keep.append(i)
        if len(keep)>2 and (p[keep[0]]-p[keep[-1]]).length_squared<1e-10:keep.pop()
        if len(keep)<3:return
        uv=[uv[i] for i in keep] if uv else None
        p=[p[i] for i in keep]
        cross=sum((a.cross(b) for a,b in zip(p,p[1:]+p[:1])),Vector())
        if cross.length_squared<1e-13:return
        if not uv:
            axes=(0,1) if abs(cross.z)>.57*cross.length else (0,2) if abs(cross.y)>abs(cross.x) else (1,2)
            lo=[min(v[k] for v in p) for k in axes];hi=[max(v[k] for v in p) for k in axes]
            uv=[tuple(.082+.84*(v[k]-lo[i])/max(.01,hi[i]-lo[i]) for i,k in enumerate(axes)) for v in p]
        if normal and cross.dot(Vector(normal))<0:p.reverse();uv.reverse()
        lane_x,lane_y,w,h=BOXES[lane]
        self.uv.append([((lane_x+9+u*(w-18))/1024,1-(lane_y+9+(1-v)*(h-18))/1024) for u,v in uv])
        i=len(self.p);self.p.extend(p);self.f.append(tuple(range(i,i+len(p))))
    def tile(self,coords,unproject,lane,repeat,normal):
        lo_u,lo_v=(math.floor(min(t[i] for t in coords)/repeat) for i in range(2))
        hi_u,hi_v=(math.ceil(max(t[i] for t in coords)/repeat) for i in range(2))
        for cu in range(lo_u,hi_u):
            for cv in range(lo_v,hi_v):
                p=clip(coords,lambda q:q[0]-cu*repeat);p=clip(p,lambda q:(cu+1)*repeat-q[0])
                p=clip(p,lambda q:q[1]-cv*repeat);p=clip(p,lambda q:(cv+1)*repeat-q[1])
                self.face([unproject(*v) for v in p],lane,normal,[(u/repeat-cu,v/repeat-cv) for u,v in p])
    def box(self,x0,x1,y0,y1,z0,z1,lane,t):
        corners=[t(x,y,z) for z in (z0,z1) for y in (y0,y1) for x in (x0,x1)]
        for ids,n in [((0,1,3,2),(0,0,-1)),((4,5,7,6),(0,0,1)),((0,1,5,4),(0,-1,0)),
                      ((2,3,7,6),(0,1,0)),((0,2,6,4),(-1,0,0)),((1,3,7,5),(1,0,0))]:
            self.face([corners[i] for i in ids],lane,t(*n))
    def object(self,name,material):
        mesh=bpy.data.meshes.new(name);mesh.from_pydata(self.p,[],self.f);mesh.update()
        layer=mesh.uv_layers.new()
        for p,uv in zip(mesh.polygons,self.uv):
            for i,j in enumerate(p.loop_indices):layer.data[j].uv=uv[i]
        o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);mesh.materials.append(material)
        mesh.calc_loop_triangles()
        print('MODEL',name,len(mesh.loop_triangles),*[tuple(round(fn(v[i] for v in self.p),5) for i in range(3)) for fn in (min,max)],flush=True)
        return o

def frame(side):
    a=side*math.pi/2;x=round(math.cos(a));y=round(math.sin(a))
    return lambda w,d,h:(x*w-y*d,y*w+x*d,h)

def works(mat):
    g=Shell()
    X,Y=5.25,4.35
    wx,wy=5.17,4.27
    grade=-.115;plinth=.25;head=3.52
    step=.58
    def lo(y):return 3.66+.111*(y+Y)
    def hi(y):return 5.102-.098*(y-step)
    def identity(x,y,z):return x,y,z
    def patch(a,b,c,d,y,t,lane):
        if b-a<.0001 or d-c<.0001:return
        g.tile([(a,c),(b,c),(b,d),(a,d)],lambda x,z:t(x,y,z),lane,1.75,t(0,1,0))
    def box(t,x,w,d0,d1,z0,z1,lane):g.box(x-w/2,x+w/2,d0,d1,z0,z1,lane,t)
    def pane(t,x,d,a,b,c,e,inset=.21):
        r=d-inset
        for xx,n in ((a,1),(b,-1)):
            g.face([t(xx,r,c),t(xx,d,c),t(xx,d,e),t(xx,r,e)],'trim',t(n,0,0))
        for z,n in ((c,1),(e,-1)):
            g.face([t(a,r,z),t(b,r,z),t(b,d,z),t(a,d,z)],'trim',(0,0,n))
        for xx in (a+.033,b-.033):
            box(t,xx,.074,r-.015,r+.075,c+.011,e-.008,'hard')
        for z in (c+.037,e-.043):
            g.box(a+.064,b-.064,r-.012,r+.078,z-.039,z+.039,'hard',t)
        g.box(a+.06,b-.06,r-.032,r-.007,c+.05,e-.048,'glass',t)
        if b-a>.99:box(t,x,.061,r-.004,r+.053,c+.047,e-.049,'paint')
        g.box(a-.059,b+.059,d-.17,d+.056,c-.062,c+.027,'trim',t)
    def service(t,d):
        a,b=-1.87,1.87;r=d-.247
        # Closed metal curtain behind real rail/jambs, visible along its bottom seal.
        for xx,n in ((a,1),(b,-1)):
            g.face([t(xx,r,.0),t(xx,d,.0),t(xx,d,2.965),t(xx,r,2.965)],'trim',t(n,0,0))
            box(t,xx*.988,.151,r-.030,r+.069,.036,2.95,'hard')
            box(t,xx*1.04,.098,d-.183,d+.035,.04,2.963,'trim')
            box(t,xx*1.034,.095,d-.104,d+.057,.09,.395,'paint')
        g.face([t(a,r,2.965),t(b,r,2.965),t(b,d,2.965),t(a,d,2.965)],'trim',(0,0,-1))
        g.box(a+.098,b-.098,r-.052,r+.011,.045,2.912,'shutter',t)
        g.box(a+.086,b-.086,r-.018,r+.070,.045,.099,'hard',t)
        box(t,0,3.84,r-.095,d-.002,2.901,3.072,'paint')
        box(t,0,4.045,d-.201,d+.063,3.04,3.147,'trim')
        box(t,0,4.005,r-.05,d+.075,grade,.054,'trim')
        for z in (.31,1.17,2.108,2.276):
            box(t,0,3.52,r-.003,r+.027,z,z+.018,'shutter')
        box(t,1.934,.151,r+.046,r+.080,.876,1.085,'hard')
    for side in range(4):
        t=frame(side)
        end=(side%2==0);wall_y=wy if end else wx;w=wx if end else wy
        openings=[(-3.65,1.02,2.42,1.16), (0,0.,2.965,3.74),(3.65,1.04,2.42,1.16)] if end else [
                    (-2.45,1.17,2.61,1.35),(0,.92,2.51,1.42),(2.42,1.20,2.53,1.15)]
        cursor=-w
        for x,z0,z1,span in openings:
            a=x-span/2;b=x+span/2
            patch(cursor,a,grade,plinth,wall_y,t,'brick')
            patch(cursor,a,plinth,head,wall_y,t,'concrete')
            patch(a,b,grade,min(plinth,z0),wall_y,t,'brick')
            patch(a,b,plinth,z0,wall_y,t,'concrete')
            patch(a,b,z1,head,wall_y,t,'concrete')
            if end and x==0.:service(t,wall_y)
            else:pane(t,x,wall_y,a,b,z0,z1)
            cursor=b
        patch(cursor,w,grade,plinth,wall_y,t,'brick')
        patch(cursor,w,plinth,head,wall_y,t,'concrete')
        if end:
            p=t(0,wall_y,0)
            roof_z=(lo(p[1]) if p[1]<step else hi(p[1]))-.080
            patch(-w,w,head,roof_z,wall_y,t,'concrete')
        else:
            ygrid=[-w,w,step if side==1 else -step]
            ygrid.sort()
            for a,b in zip(ygrid,ygrid[1:]):
                yy=t((a+b)*.5,wall_y,0)[1];zfun=lo if yy<step else hi
                za=zfun(t(a,wall_y,0)[1])-.11;zb=zfun(t(b,wall_y,0)[1])-.11
                g.tile([(a,head),(b,head),(b,zb),(a,za)],lambda x,z:t(x,wall_y,z),'concrete',1.75,t(0,1,0))
    # Anchored apron on both shutter fronts; set grade even under the thin lip.
    # Main sheet has a high-side upstand meeting the clerestory.
    for y0,y1,height in ((-Y,step,lo),(step,Y,hi)):
        g.tile([(-X,y0),(X,y0),(X,y1),(-X,y1)],lambda x,y:(x,y,height(y)),'sheet',1.76,(0,0,1))
        for side in (-1,1):
            a=(side*X,y0,height(y0));b=(side*X,y1,height(y1))
            c=(b[0],b[1],b[2]-.127);d=(a[0],a[1],a[2]-.127)
            g.face([a,b,c,d],'paint',(side,0,0))
            g.face([d,c,(side*wx,b[1],b[2]-.127),(side*wx,a[1],a[2]-.127)],'hard',(0,0,-1))
        for y,sg in ((y0,-1),(y1,1)):
            z=height(y)
            g.face([(-X,y,z),(X,y,z),(X,y,z-.127),(-X,y,z-.127)],'paint',(0,sg,0))
            if abs(y)==Y:
                # Close both service-front eaves. Return behind the wall
                # plane, not merely to its edge; the wall overlaps it
                # vertically so angled views cannot expose the sky.
                inner_y=sg*(wy-.028)
                inner_z=height(inner_y)-.127
                g.face([(-X,y,z-.127),(X,y,z-.127),(X,inner_y,inner_z),(-X,inner_y,inner_z)],
                       'hard',(0,0,-1))
    lo_z=lo(step)-.035;hi_z=hi(step)-.114
    cursor=-X
    # Roof step carries one continuous solid mullioned glazing wall, not a
    # black cavity. Contrasting galvanized apron covers its sheet junction.
    for x in (-3.72,-1.32,0.,1.32,3.72):
        a=x-.62;b=x+.62
        g.face([(cursor,step,lo_z),(a,step,lo_z),(a,step,hi_z),(cursor,step,hi_z)],'paint',(0,-1,0))
        g.face([(a,step,hi_z-.16),(b,step,hi_z-.16),(b,step,hi_z),(a,step,hi_z)],'paint',(0,-1,0))
        g.face([(a,step,lo_z),(b,step,lo_z),(b,step,lo_z+.14),(a,step,lo_z+.14)],'paint',(0,-1,0))
        g.face([(a,step+.074,lo_z+.14),(b,step+.074,lo_z+.14),(b,step+.074,hi_z-.16),(a,step+.074,hi_z-.16)],
               'glass',(0,-1,0))
        for x0 in (a,b,x):
            box(identity,x0,.052,step-.018,step+.093,lo_z+.11,hi_z-.119,'hard')
        cursor=b
    g.face([(cursor,step,lo_z),(X,step,lo_z),(X,step,hi_z),(cursor,step,hi_z)],'paint',(0,-1,0))
    g.face([(-X,step-.165,lo(step)-.003),(X,step-.165,lo(step)-.003),(X,step,lo_z+.08),(-X,step,lo_z+.08)],'hard',(0,0,1))
    # Two small in-envelope ventilation hoods on the high service roof.
    for x in (-3.55,3.55):
        y=2.19;z=hi(y)
        g.box(x-.21,x+.21,y-.24,y+.24,z-.012,min(5.13,z+.23),'hard',identity)
        g.box(x-.25,x+.25,y-.27,y+.27,z+.15,min(5.14,z+.27),'sheet',identity)
    # A single galvanized rainwater conductor on the front only. It
    # terminates into the grounded brick plinth instead of hanging over it.
    t=frame(2)
    px=4.67;pd=wy+.032
    rings=[]
    for d,z,r in ((pd-.013,.123,.035),(pd, .21,.043),(pd,3.44,.043),(pd-.052,3.568,.038)):
        rings.append([t(px+r*math.cos(i*math.tau/6),d+r*math.sin(i*math.tau/6),z) for i in range(6)])
    for a,b in zip(rings,rings[1:]):
        for i in range(6):
            j=(i+1)%6;angle=(i+.5)*math.tau/6
            g.face((a[i],a[j],b[j],b[i]),'hard',t(math.cos(angle),math.sin(angle),0))
    for z in (1.30,2.74):
        g.box(px-.061,px+.062,wy-.018,pd+.043,z-.026,z+.026,'paint',t)
    g.box(px-.103,px+.103,wy-.039,pd+.043,grade,.145,'trim',t)

    return g.object('TownServiceWorks',mat)

asset=works(packed_atlas())
# The runtime fit is piecewise affine. Split every joined plane at the
# exact strip boundaries first, so tile subdivisions cannot pull a seam
# into two differently deformed lines.
g=asset.data
split=bmesh.new()
split.from_mesh(g)
for axis,positions in ((0,(-3.02,-2.05,2.05,3.02)),
                       (1,(-1.68,-.84,.84,1.68)),
                       (2,(3.16,3.53))):
    normal=[0.,0.,0.];normal[axis]=1.
    for at in positions:
        origin=[0.,0.,0.];origin[axis]=at
        geom=list(split.verts)+list(split.edges)+list(split.faces)
        bmesh.ops.bisect_plane(split,geom=geom,dist=.000004,plane_co=origin,plane_no=normal,
            clear_inner=False,clear_outer=False)
bmesh.ops.triangulate(split,faces=list(split.faces))
split.to_mesh(g)
split.free()
g.update();g.calc_loop_triangles()
print("Morph-split shared template:",len(g.loop_triangles),"triangles",flush=True)

bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=path(ROOT,'assets','source','blender','buildings','bld_town_service_works_v01.blend'),compress=True)
bpy.ops.export_scene.gltf(filepath=path(ROOT,'assets','models','buildings','bld_town_service_works_v01.glb'),export_yup=True,export_format='GLB')
