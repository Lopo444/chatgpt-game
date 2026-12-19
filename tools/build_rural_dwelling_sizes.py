"""Build two terrain-fit dwellings with original seams and a shared diffuse atlas."""
import bpy,math,os,random,struct,sys,zlib
from mathutils import Vector,Matrix

ROOT,OUT=sys.argv[sys.argv.index('--')+1:]
def path(*p):return os.path.join(*p)
bpy.ops.wm.read_factory_settings(use_empty=True)

BOXES={
 'brick':(0,0,512,512),'slate':(0,512,512,512),'plaster':(512,0,512,512),
 'stone':(512,512,256,512),'oak':(768,512,128,256),'paint':(896,512,128,256),
 'glass':(768,768,128,256),'iron':(896,768,128,256),
}
def rgba_pixel_asset(rel):
    i=bpy.data.images.load(path(ROOT,*rel.split('/')));i.colorspace_settings.name='Non-Color'
    a=list(i.pixels[:]);w,h=i.size;bpy.data.images.remove(i)
    return a,w,h
def paint():
    a,n=bytearray(1024*1024*3),1024
    assets={lane:rgba_pixel_asset(rel) for lane,rel in {
       'brick':'tools/art_sources/field_house_mixed_brick_swatch.jpg',
       'slate':'tools/art_sources/field_house_grey_roof_swatch.jpg',
       'plaster':'assets/textures/field_materials/plaster_color.jpg',
       'stone':'tools/art_sources/concrete_debris_swatch.jpg'}.items()}
    rng=random.Random(458016)
    granules=[rng.uniform(-1,1) for _ in range(4096)]
    def coarse(x,y,s):
        u=x/s;v=y/s;ix=int(u);iy=int(v);u-=ix;v-=iy
        u=u*u*(3-2*u);v=v*v*(3-2*v)
        q=lambda k,l:granules[((ix+k)*89+(iy+l)*137)%4096]
        return (1-v)*((1-u)*q(0,0)+u*q(1,0))+v*((1-u)*q(0,1)+u*q(1,1))
    for lane,(ox,oy,w,h) in BOXES.items():
        for yy in range(h):
            for xx in range(w):
                u=max(0,min(1,(xx-9)/(w-19)));v=max(0,min(1,(yy-9)/(h-19)))
                if lane in assets:
                    tex,iw,ih=assets[lane];i=(round((1-v)*(ih-1))*iw+round(u*(iw-1)))*4
                    rgb=[tex[i+c]*255 for c in range(3)];avg=sum(rgb)/3
                    if lane=='brick':
                        white=max(0.,min(.73,(avg-143)/86.));black=max(0.,min(.25,(57-avg)/92.))
                        rgb=[c*.85*(1-white-black)+white*t+black*b+g for c,t,b,g in zip(rgb,(133,102,84),(82,64,58),(19,11,8))]
                    elif lane=='slate':rgb=[c*.75+.1*avg+q for (c,q) in zip(rgb,(11,14,15))]
                    elif lane=='plaster':
                        age=4.2*coarse(u*512,v*512,83.)
                        rgb=[c*.36+k+age for c,k in zip(rgb,(127,117,96))]
                    else:
                        row=int(v*7.);xx2=(u*4.+.5*(row%2))%1.
                        ve=(v*7.)%1.
                        shade=.21 if ve<.040 or xx2<.028 else 0.
                        rgb=[c*.43+q-91*shade+7*coarse(u*256,v*512,29.) for c,q in zip(rgb,(79,77,70))]
                else:
                    tones={'oak':(90,65,43),'paint':(97,106,89),'glass':(79,103,113),'iron':(76,70,59)}
                    b=3.4*coarse(u*119,v*220,31)+rng.uniform(-2,2)
                    if lane=='oak':b+=11*coarse(u*155,v*8,4.2)
                    if lane=='paint':b+=7*coarse(u*128,v*16,6.2)
                    if lane=='glass':b+=13*(1-v)-5*u
                    rgb=[c+b for c in tones[lane]]
                index=((yy+oy)*n+ox+xx)*3
                a[index:index+3]=bytes(max(0,min(255,round(c))) for c in rgb)
    def chunk(t,d):return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
    f=path(OUT,'dwelling_pair_atlas.png')
    raw=zlib.compress(b''.join(b'\0'+a[y*n*3:(y+1)*n*3] for y in range(n)),7)
    with open(f,'wb') as out:out.write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',n,n,8,2,0,0,0))+chunk(b'IDAT',raw)+chunk(b'IEND',b''))
    m=bpy.data.materials.new('Shared country dwelling atlas');m.use_nodes=True
    nt=m.node_tree;p=nt.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.88
    n=nt.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(f);n.image.pack()
    nt.links.new(n.outputs['Color'],p.inputs['Base Color'])
    m.use_backface_culling=True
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

def dwelling(material,medium):
    g=Shell()
    X,Y=(3.925,3.575) if medium else (3.25,3.)
    wx,wy=X-.095,Y-.095
    identity=frame(0)
    eave=4.58 if medium else 2.80
    roof_ridge=5.74 if medium else 4.30
    chimney_top=6.12 if medium else 4.99
    brick='brick' if medium else 'plaster'
    ridge_offset=0. if medium else .255
    wing_l,wing_c,wing_r=(.91,2.26,3.64)
    def plain(z):return roof_ridge-(roof_ridge-eave)*abs(z-ridge_offset)/(Y+ridge_offset if z<ridge_offset else Y-ridge_offset)
    def wing(x):return 5.44-.697*abs(x-wing_c)
    def roofline(x,y):
        z=plain(y)
        if medium and y<=0 and wing_l<=x<=wing_r:return max(z,wing(x))
        return z
    foundation= .230 if medium else .39
    def wall_patch(lo,hi,bot,top,d,t,lane):
        if hi-lo<=.001 or top-bot<=.001:return
        g.tile([(lo,bot),(hi,bot),(hi,top),(lo,top)],lambda x,y:t(x,d,y),lane,1.70,t(0,1,0))
    def fixture(x,z0,z1,w,door,d,t):
        a=x-w/2;b=x+w/2;r=d-.20
        for p,q in ((a,1),(b,-1)):
            g.face([t(p,r,z0),t(p,d,z0),t(p,d,z1),t(p,r,z1)],'stone',t(q,0,0))
        for z,q in ((z0,1),(z1,-1)):
            g.face([t(a,r,z),t(b,r,z),t(b,d,z),t(a,d,z)],'stone',(0,0,q))
        for pos in (a+.04,b-.04):
            g.box(pos-.04,pos+.04,r-.002,r+.072,z0+.032,z1-.02,'paint' if not door else 'oak',t)
        g.box(a-.046,b+.046,d-.16,d+.043,z1-.015,z1+.095,'stone',t)
        if door:
            # Center marker and two grade-contact thresholds remain obvious.
            g.box(a+.077,b-.077,r-.015,r+.024,z0+.028,z1-.054,'oak',t)
            g.box(a+.066,b-.066,r-.020,r+.076,z1-.066,z1-.006,'oak',t)
            for side in (-1,1):
                g.box(x+side*.24-.14,x+side*.24+.14,r+.025,r+.041,z0+.17,z1-.19,'oak',t)
            g.box(a-.092,b+.092,d-.188,d+.090,-.046,z0+.040,'stone',t)
            g.box(b-.27,b-.21,r+.035,r+.086,1.02,1.075,'iron',t)
            if medium:
                for x0 in (a+.10,b-.10):
                    g.box(x0-.026,x0+.026,r+.026,r+.045,z0+.28,z1-.20,'paint',t)
            return
        top=z1-.072;bottom=z0+.045
        g.box(a+.07,b-.07,r-.026,r-.009,bottom,top,'glass',t)
        g.box(a+.068,b-.068,r-.024,r+.069,z1-.095,z1-.006,'paint',t)
        g.box(a+.071,b-.071,r-.015,r+.064,bottom+.027,bottom+.078,'paint',t)
        z=bottom+(top-bottom)*(.58 if medium else .48)
        g.box(a+.071,b-.071,r-.005,r+.058,z-.028,z+.028,'paint',t)
        if medium:g.box(x-.031,x+.031,r-.008,r+.057,bottom,top,'paint',t)
        g.box(a-.11,b+.11,d-.185,d+.085,z0-.082,z0+.036,'stone',t)
    for side in range(4):
        t=frame(side);long=(side%2==0);reach=wx if long else wy;d=wy if long else wx
        openings=[]
        if long:
            if medium:
                openings=[(-2.30,.91,2.34,1.32,False),(0,.043,2.28,1.11,True),(2.32,.89,2.33,1.25,False),
                          (-2.30,3.02,4.30,.98,False),(0,3.07,4.30,.72,False),(2.32,3.0,4.32,1.26,False)]
            else:
                openings=[(-1.85,.97,2.28,1.08,False),(0,.043,2.22,1.035,True),(1.87,1.04,2.25,1.17,False)]
        elif medium:
            openings=[(0,.92,2.32,1.24,False),(0,3.04,4.27,1.21,False)]
        else:
            openings=[(0,1.02,2.31,1.33,False)]
        groups=sorted(set(x for x,_,_,_,_ in openings))
        # Where two storeys use different widths, tile across the excess small jambs.
        cursor=-reach
        for x in groups:
            group=sorted([line for line in openings if line[0]==x],key=lambda p:p[1])
            widest=max(p[3] for p in group)
            a=x-widest/2;b=x+widest/2
            wall_patch(cursor,a,-.13,foundation,d,t,'stone')
            wall_patch(cursor,a,foundation,eave,d,t,brick)
            floor=-.13
            for _,z0,z1,w,door in group:
                wall_patch(a,b,floor,min(foundation,z0),d,t,'stone')
                wall_patch(a,b,max(foundation,floor),z0,d,t,brick)
                wall_patch(a,x-w/2,z0,min(foundation,z1),d,t,'stone')
                wall_patch(x+w/2,b,z0,min(foundation,z1),d,t,'stone')
                wall_patch(a,x-w/2,max(foundation,z0),z1,d,t,brick)
                wall_patch(x+w/2,b,max(foundation,z0),z1,d,t,brick)
                fixture(x,z0,z1,w,door,d,t);floor=z1
            wall_patch(a,b,max(floor,foundation),eave,d,t,brick)
            cursor=b
        wall_patch(cursor,reach,-.13,foundation,d,t,'stone')
        wall_patch(cursor,reach,foundation,eave,d,t,brick)
        # Extend the masonry where the roofline rises (gable and cross-gable).
        if side%2!=0 or (medium and side==2):
            coords=[-reach,reach]
            if side%2:coords += [(ridge_offset if side==1 else -ridge_offset)]
            if medium and side==2:
                side_tip=plain(-d)
                hit_l=max(wing_l,wing_c-(5.44-side_tip)/.697);hit_r=min(wing_r,wing_c+(5.44-side_tip)/.697)
                coords += [-hit_l,-wing_c,-hit_r]
            coords=sorted(set(x for x in coords if abs(x)<=reach))
            for a,b in zip(coords,coords[1:]):
                top_a=roofline(*t(a,d,0)[:2])-.033;top_b=roofline(*t(b,d,0)[:2])-.033
                poly=[(a,eave),(b,eave),(b,max(eave,top_b)),(a,max(eave,top_a))]
                g.tile(poly,lambda x,y:t(x,d,y),brick,1.70,t(0,1,0))
    # Main roof and cross-gable are split at the true intersection: no
    # hidden overlapping plates or coincident faces under the visible valley.
    for a,b in ((-Y,ridge_offset),(ridge_offset,Y)):
        pieces=[(-X,X)]
        if medium and a<0:
            pieces=list(zip([-X,wing_l,wing_c,wing_r],[wing_l,wing_c,wing_r,X]))
        for x0,x1 in pieces:
            p=[(x0,a),(x1,a),(x1,b),(x0,b)]
            def mainz(x,y):return plain(y)
            def wingz(x,y):return wing(x)
            if medium and a<0 and x0>=wing_l and x1<=wing_r:
                pm=clip(p,lambda p:mainz(*p)-wingz(*p))
                pw=clip(p,lambda p:wingz(*p)-mainz(*p))
                g.tile(pm,lambda x,y:(x,y,mainz(x,y)),'slate',1.50,(0,0,1))
                g.tile(pw,lambda x,y:(x,y,wingz(x,y)),'slate',1.50,(0,0,1))
            else:
                g.tile(p,lambda x,y:(x,y,mainz(x,y)),'slate',1.50,(0,0,1))
    for side in range(4):
        t=frame(side);long=side%2==0;u=X if long else Y;d=Y if long else X
        corners=[-u,u]
        if not long:corners += [ridge_offset if side==1 else -ridge_offset]
        if medium and side==2:corners += [-wing_l,-wing_c,-wing_r]
        corners=sorted(set(corners))
        for a,b in zip(corners,corners[1:]):
            A=t(a,d,0);B=t(b,d,0)
            za=roofline(A[0],A[1]);zb=roofline(B[0],B[1])
            C=(A[0],A[1],za);D=(B[0],B[1],zb)
            E=(A[0],A[1],za-.106);F=(B[0],B[1],zb-.106)
            g.face((C,D,F,E),'oak',t(0,1,0))
            f0=t(a*(.99 if long else .985),d-.095,0);f1=t(b*(.99 if long else .985),d-.095,0)
            g.face((E,F,(f1[0],f1[1],roofline(f1[0],f1[1])-.106),
                    (f0[0],f0[1],roofline(f0[0],f0[1])-.106)),'oak',(0,0,-1))
    g.box(-X+.12,X-.12,ridge_offset-.072,ridge_offset+.072,roof_ridge-.032,roof_ridge+.021,'iron',identity)
    # Low compact chimney and tall red-brick stack ground the reference heights.
    cx=-1.46 if medium else 1.25; cy=1.12 if medium else .49
    g.box(cx-.235,cx+.235,cy-.205,cy+.205,roofline(cx,cy)-.17,chimney_top-.063,'brick',identity)
    g.box(cx-.266,cx+.266,cy-.235,cy+.235,chimney_top-.073,chimney_top,'stone',identity)
    return g.object('VillageCrossGable' if medium else 'StoneCroft',material)

mat=paint()
dwelling(mat,False);dwelling(mat,True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=path(ROOT,'assets','source','blender','buildings','bld_rural_dwelling_sizes_v01.blend'),compress=True)
bpy.ops.export_scene.gltf(filepath=path(ROOT,'assets','models','buildings','bld_rural_dwelling_sizes_v01.glb'),
 export_yup=True,export_format='GLB')
