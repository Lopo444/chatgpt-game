import os, sys, bpy, math, random, struct, zlib, json
from mathutils import Vector
R=random.Random(721306)
DATA=sys.argv[sys.argv.index('--')+1:]
ROOT,OUT,MODE=DATA
def path(*v): return os.path.join(*v)
os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
def png(fn,w,h,pix,mode=4):
    def chunk(tp,b): return struct.pack('>I',len(b))+tp+b+struct.pack('>I',zlib.crc32(tp+b)&0xffffffff)
    b=b''.join(b'\x00'+bytes(pix[i:i+w*mode]) for i in range(0,len(pix),w*mode))
    open(fn,'wb').write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6 if mode==4 else 2,0,0,0))+chunk(b'IDAT',zlib.compress(b,7))+chunk(b'IEND',b''))
def atlas():
    w=h=1024
    # RGB dilation into the transparent field avoids black halos in lower mips.
    pix=bytearray((60,79,46,0))*(w*h)
    def p(x,y,c):
        if 0<=x<w and 0<=y<h: pix[(x+y*w)*4:(x+y*w)*4+4]=bytes(c)
    def line(a,b,r,c):
        x,y=a; dx=b[0]-x;dy=b[1]-y
        n=max(1,int(math.hypot(dx,dy)*1.35))
        for i in range(n+1):
            t=i/n; px,py=round(x+dx*t),round(y+dy*t)
            for j in range(-r,r+1):
                for k in range(-r,r+1):
                    if j*j+k*k<=r*r+1:p(px+j,py+k,c)
    def needles(a,b,ca,stiff):
        dx=b[0]-a[0];dy=b[1]-a[1]; l=max(1.,math.hypot(dx,dy))
        tx,ty=dx/l,dy/l
        line(a,b, max(1,round(l/72)),(86,73,48,255))
        for i in range(max(6,round(l*.43))):
            t=(i+.5)/max(6,round(l*.43))
            x=a[0]+t*dx; y=a[1]+t*dy
            for side in [-1,1]:
                a1=R.uniform(.54,1.26)*side
                vx=tx*math.cos(a1)-ty*math.sin(a1)
                vy=ty*math.cos(a1)+tx*math.sin(a1)
                ln=R.uniform(6,14)*stiff*(.45+.55*math.sin(t*math.pi)**.45)
                d=R.randint(-15,11)
                c=tuple(max(0,min(255,n+d)) for n in ca)+(252,)
                line((x,y),(x+ln*vx,y+ln*vy),1,c)
    greens=[(79,103,65),(91,112,76),(67,94,61),(100,121,83)]
    for i in range(4):
        ox=(i%2)*512;oy=(i//2)*512
        bend=[-41,35,-20,19][i]
        def mid(p): return (ox+16+p*478, oy+256+bend*p*p+12*math.sin(p*4))
        for k in range(17):
            t=.067+k*.05;a=mid(t)
            wid=(143-97*t)*R.uniform(.56,1.08)
            for side in (1,-1):
                tip=(a[0]+R.uniform(34,109)*(1-t*.51), a[1]+side*wid*R.uniform(.82,1.17))
                needles(a,tip,greens[(k+i+(side>0))%4],1.1)
                for off in (.31,.57,.76):
                    st=(a[0]+(tip[0]-a[0])*off,a[1]+(tip[1]-a[1])*off)
                    ed=(st[0]+R.uniform(19,58)*(1-off*.4), st[1]+side*R.uniform(16,36))
                    needles(st,ed,greens[R.randrange(4)],R.uniform(.73,1.08))
        for k in range(23):
            a=mid(k/23);b=mid((k+1)/23)
            line(a,b, 2 if k<8 else 1,(89,74,52,255))
        needles(mid(.78),mid(1.),greens[(i+1)%4],1.0)
    fn=path(OUT,'spruce_spray_atlas.png');png(fn,w,h,pix)
    return fn
def bark():
    w=h=512;pix=bytearray(w*h*3);rng=random.Random(5104)
    for y in range(h):
        ty=y/h*math.tau
        for x in range(w):
            tx=x/w*math.tau
            phase=tx+.016*math.sin(ty*3+tx*5)+.018*math.sin(ty*7-tx*7)
            a=math.sin(phase*36+.9*math.sin(phase*11)+.38*math.sin(ty*13))
            b=math.sin(phase*9+1.25*math.sin(ty*3)+.32*math.sin(ty*22))
            d=81+a*13+min(0,a)**2*9 +b*11+6*math.sin(phase*49+ty*21)+rng.uniform(-7,7)
            off=(x+y*w)*3;pix[off:off+3]=bytes([int(max(0,min(255,d+9))),int(max(0,min(255,d-3))),int(max(0,min(255,d-15)))])
    fn=path(OUT,'spruce_bark.png');png(fn,w,h,pix,3);return fn
def simple(name,col,rough=0.94):
    m=bpy.data.materials.new(name);m.diffuse_color=(*col,1);m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=rough
    return m
def texmat(name,fn,alpha=False):
    m=simple(name,(.15,.28,.13) if alpha else (.26,.19,.13))
    n=m.node_tree.nodes; links=m.node_tree.links;bs=n.get('Principled BSDF')
    img=n.new('ShaderNodeTexImage');img.image=bpy.data.images.load(fn);img.image.pack()
    links.new(img.outputs['Color'],bs.inputs['Base Color'])
    if alpha:
        # During render/export use glTF's alpha material; the runtime overrides to cutout.
        links.new(img.outputs['Alpha'],bs.inputs['Alpha'])
        m.surface_render_method='DITHERED'
    return m
def mesh(name,v,f,uv,material,smooth=False):
    data=bpy.data.meshes.new(name);data.from_pydata(v,[],f);data.update()
    uvmap=data.uv_layers.new()
    for i,face in enumerate(data.polygons):
        face.use_smooth=smooth
        for j,loop in enumerate(face.loop_indices):uvmap.data[loop].uv=uv[i][j]
    ob=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(ob);data.materials.append(material);return ob
def tube(v,f,uv,centers,rs,segments,spin=0,aspect=1):
    base=len(v)
    for rc,(p,rad) in enumerate(zip(centers,rs)):
        for k in range(segments):
            a=spin+k*math.tau/segments
            q=rad*(1+.09*math.sin(a*3+rc*.63))
            v.append((p[0]+q*math.cos(a),p[1]+q*math.sin(a)*aspect,p[2]))
    for g in range(len(centers)-1):
        for k in range(segments):
            n=(k+1)%segments
            f.append((base+g*segments+k,base+g*segments+n,base+(g+1)*segments+n,base+(g+1)*segments+k))
            h=centers[g][2]*.49;h2=centers[g+1][2]*.49
            uv.append([(k/segments,h),((k+1)/segments,h),((k+1)/segments,h2),(k/segments,h2)])
def sculpt():
    bark_m=texmat('Spruce bark | original procedural PBR color',bark())
    leaf_m=texmat('Spruce spray | original high-detail alpha atlas',atlas(),True)
    v=[];f=[];u=[]
    levels=[-.07,.17,.57,1.2,2.2,3.3,4.55,5.8,6.95,7.75,7.92]
    rs=[.31,.265,.229,.201,.167,.137,.107,.071,.04,.014,.003]
    centers=[(.038*z*math.sin(z*.28),.026*z*math.sin(.68+z*.29),z) for z in levels]
    tube(v,f,u,centers,rs,8,.3,.94)
    tv=[];tf=[];tu=[]
    def card(a,b,middle,direction,width,variant):
        # Six-vertex bowed strip; four deterministic triangles per spray.
        start=len(tv); tv.extend([a-direction*width*.11,a+direction*width*.11,middle-direction*width*.58,middle+direction*width*.58,b-direction*width*.07,b+direction*width*.07])
        ox=(variant%2)*.5;oy=(1-(variant//2))*.5
        coords=[(ox+.013,oy+.037),(ox+.013,oy+.463),(ox+.245,oy+.037),(ox+.245,oy+.463),(ox+.488,oy+.037),(ox+.488,oy+.463)]
        for inds in ((0,2,3,1),(2,4,5,3)):
            tf.append(tuple(start+j for j in inds));tu.append([coords[j] for j in inds])
    phase=R.random()*math.tau
    for lev,(z,n,length) in enumerate([(1.55,4,1.7),(2.14,6,2.0),(2.78,6,1.9),(3.47,6,1.73),(4.08,6,1.49),(4.71,6,1.37),(5.29,5,1.2),(5.91,5,.92),(6.47,5,.75),(6.97,4,.61),(7.31,5,.45),(7.61,4,.34),(7.81,4,.24)]):
        for j in range(n):
            angle=j*math.tau/n+phase+lev*1.45+R.uniform(-.21,.21)
            a=Vector((.038*z*math.sin(z*.28),.026*z*math.sin(.68+z*.29),z+R.uniform(-.24,.23)))
            d=Vector((math.cos(angle),math.sin(angle),0)); t=Vector((-d.y,d.x,0))
            l=length*R.uniform(.74,1.14)
            if lev==0 and j%3==0:l*=.61
            tip=a+d*l+Vector((0,0,R.uniform(.005,.21)+(lev-5)*.03))
            mid=a+(tip-a)*.54+Vector((0,0,-.12+R.uniform(-.14,.085)))
            width=l*R.uniform(.42,.62)+(0.14 if lev<8 else .145)
            tilt=R.uniform(.36,.87)*(1 if (j+lev)%2==0 else -1)
            up=Vector((0,0,1))
            card(a,tip,mid,(t*math.cos(tilt)+up*math.sin(tilt)).normalized(),width,R.randrange(4))
            # Upright layered needles and converging twigs, no stacked conical rings.
            a2=a+(tip-a)*.18; b2=a+(tip-a)*R.uniform(.68,.87)+t*l*R.uniform(-.25,.26)+up*.14
            wing=R.uniform(1.0,2.1)*(-1 if (j+lev)%2==0 else 1)
            dir2=(t+up*wing).normalized()
            card(a2,b2,mid+up*.055,dir2,width*R.uniform(.66,.87),R.randrange(4))
            if 3<=lev<=11 and j%2==0:
                # Smaller asymmetric interior tufts break up the exposed center.
                anchor=a+d*l*.12+up*R.uniform(.07,.24)
                reach=anchor+d*l*R.uniform(.37,.61)+t*l*R.uniform(-.28,.25)+up*R.uniform(.11,.39)
                vdir=(t*.69+up*(.72 if (j+lev)%3 else -.72)).normalized()
                card(anchor,reach,(anchor+reach)*.5+up*.05,vdir,width*.71,R.randrange(4))
            if lev<4 and j%2==0:
                # Exposed woody bough attachment, separate from the leafy spray.
                ix=len(v)
                for step, p in enumerate((a-up*.025, a+d*(.28*l)-up*.095)):
                    rad=(.056 if not step else .016)*(1.-lev*.11)
                    for k in range(4):
                        th=k*math.pi/2
                        v.append(p+rad*(t*math.cos(th)+up*math.sin(th)))
                for k in range(4):
                    q=(k+1)%4
                    f.append((ix+k,ix+q,ix+q+4,ix+k+4)); u.append([(k*.16,.05),(q*.16,.05),(q*.16,.43),(k*.16,.43)])
                short=a+d*(.57*l)+t*(.18*l if j%4 else -.19*l)
                short.z-=.14
                card(a,short,(a+short)*.5-up*.06,(t*.48+up*.83).normalized(),width*.72,R.randrange(4))
    trunk=mesh('Spruce Bark',v,f,u,bark_m,True)
    leaves=mesh('Spruce Needles',tv,tf,tu,leaf_m)
    return [trunk,leaves]
def baseline():
    bpy.ops.import_scene.gltf(filepath=path(ROOT,'assets','models','terrain','ter_crown_v01.glb'))
    crown=[ob for ob in bpy.context.scene.objects if ob.type=='MESH'][0];crown.location.z=5.3
    col=bpy.data.materials.new('Portable crown');col.use_nodes=True
    bs=col.node_tree.nodes.get('Principled BSDF'); vc=col.node_tree.nodes.new('ShaderNodeVertexColor')
    vc.layer_name=crown.data.color_attributes.active_color.name
    mix=col.node_tree.nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1;mix.inputs[2].default_value=(.46,.60,.40,1)
    col.node_tree.links.new(vc.outputs[0],mix.inputs[1]);col.node_tree.links.new(mix.outputs[0],bs.inputs['Base Color']);crown.data.materials.clear();crown.data.materials.append(col)
    bpy.ops.mesh.primitive_cone_add(vertices=8,radius1=.40,radius2=.24,depth=4.8,location=(0,0,2.4))
    trunk=bpy.context.object;trunk.data.materials.append(simple('Portable trunk',(.25,.16,.08)))
    return [trunk,crown]
def render(objs,prefix):
    def point(obj,pos):obj.rotation_euler=(Vector(pos)-obj.location).to_track_quat('-Z','Y').to_euler()
    mat=simple('Soft forest clearing',(.158,.19,.103))
    bpy.ops.mesh.primitive_plane_add(size=200);bpy.context.object.data.materials.append(mat)
    s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=16;s.cycles.use_denoising=True
    s.render.threads_mode='FIXED';s.render.threads=3
    s.render.resolution_x=1920;s.render.resolution_y=1080;s.render.resolution_percentage=100
    s.world=bpy.data.worlds.new('Neutral cool daylight');s.world.use_nodes=True;s.world.node_tree.nodes['Background'].inputs[0].default_value=(.49,.59,.78,1);s.world.node_tree.nodes['Background'].inputs[1].default_value=.68
    bpy.ops.object.light_add(type='SUN',location=(6,-7,11));sun=bpy.context.object;sun.data.energy=2.35;sun.data.angle=.11;point(sun,(0,0,1))
    bpy.ops.object.camera_add();cam=bpy.context.object;s.camera=cam
    for frame,campos,target,angle in [('eye',(6.8,-10.4,1.66),(0,0,3.95),28.5),('rts',(14,-19,22),(0,0,3.0),54),('detail',(2.2,-4.0,1.65),(0,0,2.12),44)]:
        cam.location=campos;point(cam,target);cam.data.lens=angle
        s.render.filepath=path(OUT,prefix+'_'+frame+'.png')
        bpy.ops.render.render(write_still=True)
if MODE=='baseline':
    render(baseline(),'spruce_base_full')
else:
    objs=sculpt()
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objs: ob.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    dest=path(ROOT,'assets','source','blender','terrain','ter_spruce_mature_v01.blend')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=dest,compress=True)
    # Join only the export copy so Godot can instance one Mesh with two surfaces.
    bpy.ops.object.join(); obj=bpy.context.object
    obj.name='MatureSpruce';obj.data.name='MatureSpruce'
    print('MESH_AUDIT',len(obj.data.vertices),sum(len(p.vertices)-2 for p in obj.data.polygons),len(obj.data.materials),flush=True)
    bpy.ops.export_scene.gltf(filepath=path(ROOT,'assets','models','terrain','ter_spruce_mature_v01.glb'),use_selection=True,export_format='GLB',export_yup=True)
    # Blender exports its dithered source material as BLEND. Runtime forest
    # surfaces need deterministic depth writes, so mark the exported atlas MASK.
    glb=path(ROOT,'assets','models','terrain','ter_spruce_mature_v01.glb')
    with open(glb,'rb') as stream:
        data = stream.read()
    magic, ver, length = struct.unpack_from('<4sII',data)
    jbytes, tag = struct.unpack_from('<I4s',data,12)
    assert magic == b'glTF' and ver == 2 and length == len(data) and tag == b'JSON'
    info=json.loads(data[20:20+jbytes])
    for material in info['materials']:
        if material['name'].startswith('Spruce spray'):
            material['alphaMode']='MASK'
            material['alphaCutoff']=.36
        else:
            material['doubleSided']=False
    payload=json.dumps(info,separators=(',',':'),ensure_ascii=False).encode('utf-8')
    payload+=b' '*(-len(payload)%4)
    tail=data[20+jbytes:]
    with open(glb,'wb') as stream:
        stream.write(struct.pack('<4sIII4s',magic,ver,20+len(payload)+len(tail),len(payload),tag)+payload+tail)
    render([obj],'spruce_final')
