import bpy,sys,os
from mathutils import Vector
ROOT,OUT,MODE=sys.argv[sys.argv.index('--')+1:]
def path(*p):return os.path.join(*p)
bpy.ops.wm.read_factory_settings(use_empty=True)
def flat(name,rgb,rough=.91):
    m=bpy.data.materials.new(name);m.use_nodes=True
    n=m.node_tree.nodes.get('Principled BSDF');n.inputs['Base Color'].default_value=(*rgb,1)
    n.inputs['Roughness'].default_value=rough
    return m
def baseline():
    bpy.ops.import_scene.gltf(filepath=path(ROOT,'assets','models','buildings','bld_ruin_v02.glb'))
    for ob in bpy.context.scene.objects:
        if ob.type!='MESH':continue
        pts=[ob.matrix_world@v.co for v in ob.data.vertices]
        print('STOCK',ob.name,len(ob.data.materials),sum(len(p.vertices)-2 for p in ob.data.polygons),*[tuple(round(fn(v[i] for v in pts),5) for i in range(3)) for fn in (min,max)],flush=True)
        attr=ob.data.color_attributes.active_color
        if attr:
            material=flat('Existing portable ruin vertex paint',(.28,.23,.20))
            nodes=material.node_tree.nodes;vc=nodes.new('ShaderNodeVertexColor');vc.layer_name=attr.name
            material.node_tree.links.new(vc.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
            ob.data.materials.clear();ob.data.materials.append(material)
def render(prefix):
    bpy.ops.mesh.primitive_plane_add(size=100,location=(0,0,-.021))
    bpy.context.object.data.materials.append(flat('Neutral compacted yard',(.15,.132,.111),.99))
    def point(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
    scene=bpy.context.scene
    scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=12;scene.cycles.use_denoising=True
    scene.render.threads_mode='FIXED';scene.render.threads=2
    scene.render.resolution_x=1920;scene.render.resolution_y=1080;scene.render.resolution_percentage=100
    scene.world=bpy.data.worlds.new('Reference sky');scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes['Background'];bg.inputs[0].default_value=(.60,.65,.74,1);bg.inputs[1].default_value=.61
    bpy.ops.object.light_add(type='SUN',location=(-5,1,10));sun=bpy.context.object;sun.data.energy=2.35;sun.data.angle=.105;point(sun,(0,0,1))
    bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam
    for name,eye,target,lens in [('eye',(9.6,11.1,1.65),(0,0,1.0),45),('rts',(13.2,16.1,17),(0,0,.30),51),('detail',(3.0,7.0,2.23),(1,1.7,.53),48)]:
        cam.location=eye;point(cam,target);cam.data.lens=lens
        scene.render.filepath=path(OUT,prefix+'_'+name+'.png');bpy.ops.render.render(write_still=True)
if MODE=='baseline':
    baseline();render('rubble_before')

import math, random, struct, zlib, bmesh
from mathutils import Matrix
def make_atlas():
    size=1024
    pixels=bytearray(size*size*3)
    rng=random.Random(29261)
    hash8=[rng.uniform(-1,1) for i in range(8192)]
    granules=[rng.uniform(-1.,1.) for i in range(8192)]
    palettes=[(116,99,81),(137,108,89),(154,118,95),(133,125,110),
              (153,144,127),(113,107,97),(165,157,136),(144,129,111)]
    def noise(x,y,f):
        bx,by=int(x/f),int(y/f)
        u=x/f-bx;v=y/f-by
        u=u*u*(3-2*u);v=v*v*(3-2*v)
        p=lambda i,j:hash8[((bx+i)*229+(by+j)*163)%8192]
        return (1-v)*((1-u)*p(0,0)+u*p(1,0))+v*((1-u)*p(0,1)+u*p(1,1))
    # A small, locally tracked CC0 swatch is used only in the baked aggregate lanes.
    swatch=bpy.data.images.load(path(ROOT,'tools','art_sources','concrete_debris_swatch.jpg'))
    swatch.colorspace_settings.name='Non-Color'
    scan=list(swatch.pixels[:]);sw,sh=swatch.size
    bpy.data.images.remove(swatch)
    for y in range(size):
        for x in range(size):
            lane=x//256+(y//512)*4
            u,v=x%256,y%512
            wear=noise(u+lane*61,v,51)*8+noise(u,v,17)*4+noise(u,v,3)*3
            grain=rng.uniform(-4,4)
            if lane in (0,3,4,5,6,7):
                i,j=int(u/6),int(v/6);kx=u%6;ky=v%6
                q=granules[(i*223+j*311+lane*67)%8192]
                if q>.45 and (kx-2-j%2)**2+(ky-2-i%2)**2<(2.7*q)**2:
                    grain+=q*(16 if (i+j)%3!=0 else -23)
            else:
                grain+=noise(u,v*.38,6)*3
                if rng.random()<.07:grain-=rng.uniform(5,20)
            if lane==7:wear+=noise(u+14,v,8)*5
            p=(y*size+x)*3
            if lane in (0,7):
                # Keep aggregate readable in the near view without contrast shimmer in RTS.
                sx=(u+(71 if lane==7 else 0))%sw
                sy=(v+(95 if lane==7 else 0))%sh
                off=(sy*sw+sx)*4
                amount=.70 if lane==0 else .77
                pixels[p:p+3]=bytes(max(0,min(255,round((c+wear+grain)*(1-amount)+scan[off+i]*255*amount)))
                    for i,c in enumerate(palettes[lane]))
            else:
                pixels[p:p+3]=bytes(max(0,min(255,round(c+wear+grain))) for c in palettes[lane])
    def pack(tag,data):return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data)&0xffffffff)
    png=b'\x89PNG\r\n\x1a\n'+pack(b'IHDR',struct.pack('>IIBBBBB',size,size,8,2,0,0,0))
    png+=pack(b'IDAT',zlib.compress(b''.join(b'\0'+pixels[y*size*3:(y+1)*size*3] for y in range(size)),7))+pack(b'IEND',b'')
    dest=path(OUT,'historic_rubble_atlas.png')
    with open(dest,'wb') as f:f.write(png)
    return dest

def authored():
    rng=random.Random(929118)
    vertices=[];faces=[];tex=[]; smooth=[]
    # Irregular partial perimeter spans and interior fans. All purely cosmetic.
    clusters=[(-2.76,1.97,1.70,2.24,.63),(1.28,2.07,2.20,1.43,.53),
              (-2.77,-1.63,1.19,1.67,.48),(.74,-2.17,2.34,1.46,.39),
              (2.40,.26,1.57,1.15,.32)]
    xmin,xmax=-4.04979,4.17758
    ymin,ymax=-4.03350,4.06072
    zmin,zmax=-.21076,.84953
    def vert(v):
        x,y,z=v
        return (min(xmax,max(xmin,x)),min(ymax,max(ymin,y)),min(zmax,max(zmin,z)))
    def face(points,lane,soft=False):
        p=[Vector(v) for v in points]
        if len(p)<3 or (p[1]-p[0]).cross(p[2]-p[0]).length_squared<1e-11:return
        start=len(vertices);vertices.extend(points);faces.append(tuple(range(start,start+len(points))));smooth.append(soft)
        normal=(p[1]-p[0]).cross(p[2]-p[0]).normalized()
        axes=(0,1) if abs(normal.z)>.54 else ((0,2) if abs(normal.y)>.58 else (1,2))
        lo=[min(v[a] for v in p) for a in axes]
        hi=[max(v[a] for v in p) for a in axes]
        span=[max(.038,h-l) for h,l in zip(hi,lo)]
        u0=rng.uniform(.048,.35);v0=rng.uniform(.048,.35)
        us=min(.5,span[0]*.53);vs=min(.53,span[1]*.43)
        x0=(lane%4)*.25;y0=(1-lane//4)*.5
        tex.append([(x0+(u0+(v[axes[0]]-lo[0])/span[0]*us)*.25,
                     y0+(v0+(v[axes[1]]-lo[1])/span[1]*vs)*.5) for v in p])
    def profile(n):
        if n==8:
            cut=[rng.uniform(.1,.35) for i in range(8)]
            return [(-1+cut[0],-1),(1-cut[1],-1),(1,-1+cut[2]),(1,1-cut[3]),(1-cut[4],1),(-1+cut[5],1),(-1,1-cut[6]),(-1,-1+cut[7])]
        return [(math.cos(2*math.pi*i/n),math.sin(2*math.pi*i/n)) for i in range(n)]
    def fragment(x,y,z,d,lane,direction,pitch=0,n=8,cap=None):
        a,b,h=d
        transform=Matrix.Rotation(direction,3,'Z') @ Matrix.Rotation(pitch,3,'Y') @ Matrix.Rotation(rng.uniform(-.23,.23),3,'X')
        foot=profile(n);rings=[]
        for layer in range(3):
            ring=[]
            for i,(u,v) in enumerate(foot):
                scale=rng.uniform(.88,1.07)*(1 if layer==1 else .86 if layer==0 else rng.uniform(.67,.96))
                up=(-.5,.26,.50)[layer]
                p=transform@Vector((u*a*.5*scale,v*b*.5*scale,h*(up+rng.uniform(-.09,.09))))
                ring.append(vert(p+Vector((x,y,z))))
            rings.append(ring)
        for i in range(n):
            j=(i+1)%n
            face([rings[0][i],rings[0][j],rings[1][j],rings[1][i]],lane)
            face([rings[1][i],rings[1][j],rings[2][j],rings[2][i]],cap if cap is not None and i%3==1 else lane)
        center=vert(sum((Vector(p) for p in rings[2]),Vector())/n)
        for i in range(n):face([rings[2][i],rings[2][(i+1)%n],center],cap if cap is not None else lane)
        if z>.25:face(list(reversed(rings[0])),lane) # exposed underside of overhang only
    def pile(cx,cy,sx,sy,h,k):
        n=14;ring=[]
        for j in range(4):
            ring.append([])
            for i in range(n):
                theta=i*2*math.pi/n
                r=(1.,.73,.43,.15)[j]*rng.uniform(.85,1.10)
                z=(-.145 if j==0 else (.0,.10,.43,.71)[j]*h)+rng.uniform(-.028,.028)
                p=(cx+math.cos(theta)*sx*r,cy+math.sin(theta)*sy*r,z)
                ring[-1].append(vert(p))
        for j in range(3):
            for i in range(n):
                k1=(i+1)%n
                a,b,c,d=ring[j][i],ring[j][k1],ring[j+1][i],ring[j+1][k1]
                tone=7 if j==0 else 0 if (i+j+k)%6!=0 else 7
                face([a,b,c],tone,True);face([b,d,c],tone,True)
        c=(cx,cy,h*.74)
        for i in range(n):face([ring[-1][i],ring[-1][(i+1)%n],c],0,True)
    for i,data in enumerate(clusters):pile(*data,i)
    # Lazy, shallow angular slabs and shorter blocks anchor the larger ridges.
    groups=[(-2.75,2.14,1.30,.63,.27,.13),(-3.11,1.04,1.13,.65,.26,1.25),
            (-2.31,1.79,.87,.49,.25,-.52),(-2.68,2.25,.84,.46,.23,.22),
            (1.64,2.34,1.52,.59,.31,.05),(.92,2.38,.84,.49,.23,-.14),
            (2.55,1.93,1.04,.65,.22,-.35),(1.31,1.74,.96,.65,.15,-.65),
            (-2.84,-1.67,1.30,.61,.25,-1.36),(-2.92,-.89,.81,.55,.24,1.85),
            (-2.55,-2.24,.90,.55,.26,1.02),(-.06,-2.61,1.35,.57,.17,.12),
            (.48,-2.32,1.04,.60,.25,.1),(1.38,-2.52,1.26,.62,.19,-.1),
            (2.42,.31,1.51,.69,.23,-.70),(2.96,.06,.90,.49,.20,-.77)]
    for i,(x,y,a,b,c,angle) in enumerate(groups):
        h=.237 if i in (3,5,12,13) else .165
        fragment(x,y,h+c*.45,(a*.88,b,c),[5,4,3,1,6][i%5],angle,rng.uniform(-.36,.30),8,4 if i%3==0 else None)
    # The cap keeps the stock top height, with a broad fractured wedge under
    # its full underside extending down into the aggregate core.
    fragment(-2.83,2.20,.70,(.68,.43,.25),3,.27,.20,8,6)
    continuation=rng.getstate()
    fragment(-2.88,2.175,.464,(.60,.49,.39),5,-.19,.13,5,3)
    rng.setstate(continuation)
    # Two partially emerged foundation runs give the eye an architectural L,
    # not a full perimeter barrier. Missing blocks taper into compacted aggregate.
    for i,(x,y,h,a,angle) in enumerate((
        (-3.40,-2.73,.23,.66,.02),(-2.73,-2.73,.16,.56,-.04),
        (-2.19,-2.72,.115,.47,.08),(-3.48,-2.32,.29,.62,math.pi/2),
        (-3.48,-1.69,.31,.61,math.pi/2-.06),(-3.47,-1.09,.22,.47,1.64),
        (-3.43,-.57,.13,.46,1.48),(-3.36,-.10,.087,.34,1.64),
        (-3.42,-1.90,.34,.51,math.pi/2+.025))):
        center=.11 if i==8 else -.015
        fragment(x,y,center+h*.48,(a,.37,h),3 if i%3!=0 else 5,angle,.04,5,
                 4 if i in (0,3,5,8) else None)
    for i,(cx,cy,sx,sy,h) in enumerate(clusters):
        for j in range(11):
            t=rng.uniform(0,math.tau);r=rng.uniform(.32,1.18)
            x=cx+math.cos(t)*sx*r;y=cy+math.sin(t)*sy*r
            z=max(.022,(.78-r)*h*.73)
            a=rng.uniform(.11,.37)*(1.35 if j%4==0 else 1)
            lane=rng.choices((1,2,3,4,5,6,7),(2,1,2,2,1,1,1))[0]
            fragment(x,y,z,(a,a*rng.uniform(.52,.86),a*rng.uniform(.34,.61)),lane,rng.uniform(0,math.tau),rng.uniform(-.5,.5),5 if j%4==0 else 4,lane if j%7==0 else None)
    for i,(x,y,z) in enumerate(((-3.975,1.78,-.034),(4.10,.14,-.027),(1.40,4.01,-.019),(.89,-3.99,-.018),(-2.61,2.14,-.15))):
        fragment(x,y,z,(.34,.32,.19),5 if i%2==0 else 0,i*.33,.10,5)
    mesh=bpy.data.meshes.new('HistoricMasonryDebris');mesh.from_pydata(vertices,[],faces);mesh.update()
    uv=mesh.uv_layers.new()
    for poly,coords in zip(mesh.polygons,tex):
        for i,li in enumerate(poly.loop_indices):uv.data[li].uv=coords[i]
        poly.use_smooth=smooth[poly.index]
    converted=bmesh.new()
    converted.from_mesh(mesh)
    bmesh.ops.remove_doubles(converted,verts=list(converted.verts),dist=.000002)
    converted.to_mesh(mesh)
    converted.free()
    mesh.update()
    m=flat('Shared historic rubble: masonry, fired brick, mortar and aggregate',(.32,.28,.23),.91)
    nt=m.node_tree;n=nt.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(make_atlas());n.image.pack()
    nt.links.new(n.outputs['Color'],nt.nodes.get('Principled BSDF').inputs['Base Color'])
    ob=bpy.data.objects.new('HistoricMasonryDebris',mesh);bpy.context.collection.objects.link(ob);mesh.materials.append(m)
    print('RUBBLE_TRIANGLES',sum(len(p.vertices)-2 for p in mesh.polygons),flush=True)
    print('RUBBLE_BOUNDS',*[tuple(round(fn(v[i] for v in vertices),5) for i in range(3)) for fn in (min,max)],flush=True)
    return ob

if MODE != 'baseline':
    ob=authored()
    if MODE in ('final','verified'):
        bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=path(ROOT,'assets','source','blender','buildings','bld_historic_rubble_v01.blend'),compress=True)
        bpy.ops.export_scene.gltf(filepath=path(ROOT,'assets','models','buildings','bld_historic_rubble_v01.glb'),use_selection=True,export_format='GLB',export_yup=True)
    render('rubble_verified' if MODE=='verified' else 'rubble_final' if MODE=='final' else 'rubble_candidate')
