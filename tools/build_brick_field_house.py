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
    bpy.ops.import_scene.gltf(filepath=path(ROOT,'assets','models','buildings','bld_row_house_v01.glb'))
    for ob in bpy.context.scene.objects:
        if ob.type!='MESH':continue
        pts=[ob.matrix_world@v.co for v in ob.data.vertices]
        print('STOCK',ob.name,len(ob.data.materials),sum(len(p.vertices)-2 for p in ob.data.polygons),*[tuple(round(fn(v[i] for v in pts),5) for i in range(3)) for fn in (min,max)],flush=True)
        attr=ob.data.color_attributes.active_color
        if attr:
            material=flat('Existing portable brick field house vertex paint',(.28,.23,.20))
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
    for name,eye,target,lens in [('eye',(10.,15.,1.65),(0,.3,2.8),40),('rts',(13.2,16.1,17),(0,0,2.4),42),('detail',(3.0,8.6,1.65),(1.3,3.65,1.86),45)]:
        cam.location=eye;point(cam,target);cam.data.lens=lens
        scene.render.filepath=path(OUT,prefix+'_'+name+'.png');bpy.ops.render.render(write_still=True)
if MODE=='baseline':
    baseline();render('house_before')

import math, random, struct, zlib, bmesh
from mathutils import Matrix# All authored architecture stays inside the original field-house envelope.
SIZE=1024
LANES={'brick':(0,0,512,512),'slate':(0,512,512,512),'stone':(512,0,256,256),'oak':(768,0,256,256),
       'paint':(512,256,256,256),'glass':(768,256,256,256),'mortar':(512,512,256,256),'iron':(768,512,256,256),
       'arch':(512,768,256,256),'shade':(768,768,256,256)}

def atlas():
    def sample(scan):
        im=bpy.data.images.load(path(ROOT,'tools','art_sources',scan))
        im.colorspace_settings.name='Non-Color'
        a=list(im.pixels[:]);n=int(im.size[0]);bpy.data.images.remove(im)
        return a,n
    brick,bn=sample('field_house_mixed_brick_swatch.jpg')
    slate,sn=sample('field_house_grey_roof_swatch.jpg')
    pix=bytearray(SIZE*SIZE*3);rng=random.Random(64511)
    rr=[rng.uniform(-1,1) for _ in range(4129)]
    def noise(x,y,s):
        a,b=int(x/s),int(y/s);u=x/s-a;v=y/s-b
        u=u*u*(3-2*u);v=v*v*(3-2*v)
        h=lambda i,j:rr[((a+i)*737+(b+j)*231)%len(rr)]
        return (1-v)*((1-u)*h(0,0)+u*h(1,0))+v*((1-u)*h(0,1)+u*h(1,1))
    colors={'stone':(149,140,119),'oak':(92,74,57),'paint':(114,105,83),'glass':(75,95,102),
            'mortar':(116,105,87),'iron':(74,73,65),'arch':(130,94,73),'shade':(70,61,51)}
    for lane,(ox,oy,w,h) in LANES.items():
        for y in range(h):
            for x in range(w):
                u=max(0,min(w-17,x-8));v=max(0,min(h-17,y-8))
                if lane in ('brick','slate'):
                    scans,n=(brick,bn) if lane=='brick' else (slate,sn)
                    sx=int(u/(w-17)*(n-1));sy=n-1-int(v/(h-17)*(n-1))
                    p=(sy*n+sx)*4
                    vals=[255*z for z in scans[p:p+3]]
                    avg=sum(vals)/3
                    if lane=='brick':
                        vals=[z*.80+avg*.09+q for z,q in zip(vals,(13,8,3))]
                        # Reclaimed bricks vary but the repeating pure-white/black spots
                        # should not dominate from the tactical view.
                        avg=sum(vals)/3.
                        hi=max(0.,min(.70,(avg-124.)/93.))
                        lo=max(0.,min(.22,(71.-avg)/120.))
                        vals=[z*(1-hi-lo)+hi*q+lo*r for z,q,r in zip(vals,(148,132,108),(84,75,61))]
                    else:
                        vals=[z*.74+avg*.12+q for z,q in zip(vals,(10,13,15))]
                else:
                    vals=colors[lane]
                    fade=noise(u,v,34)*4.0+noise(u,v,9)*2.0+rng.uniform(-2.5,2.5)
                    if lane=='oak':
                        fade+=noise(u,v*.12,7)*8+noise(u,v*.08,2.5)*4
                        fade+=-9*(v/(h-17))**4
                    if lane=='glass':
                        fade=noise(u,v,75)*1.6+8*(1-v/(h-17))-5*(u/(w-17))**2
                    if lane=='arch':
                        fade+=noise(u+19,v,15)*4
                        # Fine mortar inside the shallow baked header lanes.
                        if (u-0.075*v)%26.0 < 1.45:
                            vals=(127,111,93)
                    if lane in ('stone','mortar','arch') and rng.random()<.076:fade-=rng.uniform(2,12)
                    if lane=='paint':fade+=noise(u,v*.17,11)*4
                    vals=[c+fade for c in vals]
                i=((y+oy)*SIZE+x+ox)*3
                pix[i:i+3]=bytes(round(max(0,min(255,q))) for q in vals)
    def pack(t,d):return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
    f=path(OUT,'brick_field_house_atlas.png')
    bits=b''.join(b'\0'+pix[y*SIZE*3:(y+1)*SIZE*3] for y in range(SIZE))
    with open(f,'wb') as out:
        out.write(b'\x89PNG\r\n\x1a\n'+pack(b'IHDR',struct.pack('>IIBBBBB',SIZE,SIZE,8,2,0,0,0))
            +pack(b'IDAT',zlib.compress(bits,7))+pack(b'IEND',b''))
    return f

class Shell:
    def __init__(self):self.verts=[];self.faces=[];self.uvs=[];self.lanes=[]
    def face(self,p,lane,uv=None,normal=None):
        if len(p)<3:return
        p=list(map(Vector,p)); uv=uv or [(0,0),(1,0),(1,1),(0,1)][:len(p)]
        n=(p[1]-p[0]).cross(p[2]-p[0])
        if n.length_squared<1e-15:return
        if normal and n.dot(Vector(normal))<0:p.reverse();uv=list(reversed(uv))
        i=len(self.verts);self.verts.extend(p);self.faces.append(tuple(range(i,i+len(p))));self.lanes.append(lane)
        ox,oy,w,h=LANES[lane];self.uvs.append([((ox+8+a*(w-16))/SIZE,1-(oy+8+(1-b)*(h-16))/SIZE) for a,b in uv])
    def panel(self,x0,x1,z0,z1,d,lane,trans):
        self.face([trans(x0,d,z0),trans(x1,d,z0),trans(x1,d,z1),trans(x0,d,z1)],lane,
                  normal=trans(0,1,0))
    def box(self,x0,x1,d0,d1,z0,z1,lane,t):
        corners=[t(x,d,z) for z in (z0,z1) for d in (d0,d1) for x in (x0,x1)]
        for ids,n in [((0,1,3,2),(0,0,-1)),((4,5,7,6),(0,0,1)),((0,1,5,4),(0,-1,0)),
                      ((2,3,7,6),(0,1,0)),((0,2,6,4),(-1,0,0)),((1,3,7,5),(1,0,0))]:
            self.face([corners[i] for i in ids],lane,normal=t(*n))
    def quad_uv_world(self,x0,x1,z0,z1,d,transform,lane='brick',physical=1.70):
        if x1<=x0 or z1<=z0:return
        ix0=math.floor(x0/physical);ix1=math.ceil(x1/physical)
        iy0=math.floor(z0/physical);iy1=math.ceil(z1/physical)
        for ix in range(ix0,ix1):
            for iy in range(iy0,iy1):
                lx=max(x0,ix*physical);rx=min(x1,(ix+1)*physical)
                bz=max(z0,iy*physical);tz=min(z1,(iy+1)*physical)
                if rx-lx<.00001 or tz-bz<.00001:continue
                pts=[(lx,bz),(rx,bz),(rx,tz),(lx,tz)]
                self.face([transform(x,d,z) for x,z in pts],lane,[(x/physical-ix,z/physical-iy) for x,z in pts],
                          normal=transform(0,1,0))
    def object(self,material):
        name='EstateBrickFieldHouse'
        mesh=bpy.data.meshes.new(name);mesh.from_pydata(self.verts,[],self.faces);mesh.update()
        uv=mesh.uv_layers.new(); color=mesh.color_attributes.new(name="WeatherTone",type="BYTE_COLOR",domain="CORNER")
        for p,coords in zip(mesh.polygons,self.uvs):
            for j,i in enumerate(p.loop_indices):
                uv.data[i].uv=coords[j]
                shade=1.
                if self.lanes[p.index]=='brick':
                    v=mesh.vertices[mesh.loops[i].vertex_index].co; x,y,z=v
                    h=.53*math.sin(x*.72+y*.47+z*.93)+.47*math.cos(x*.36-y*.88+z*1.26)
                    shade=.968+.028*h-.064*math.exp(-max(0.,z)*1.32)
                elif self.lanes[p.index]=='slate':
                    x,y,z=mesh.vertices[mesh.loops[i].vertex_index].co
                    shade=.957+.028*math.sin(x*.60+y*.53)+.015*math.cos(y*.72-x*.48)
                color.data[i].color_srgb=(shade,shade,shade,1.)
        data=bmesh.new();data.from_mesh(mesh)
        bmesh.ops.remove_doubles(data,verts=list(data.verts),dist=.000001)
        data.to_mesh(mesh);data.free();mesh.update()
        ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob);mesh.materials.append(material)
        return ob

def authored():
    g=Shell()
    identity=lambda x,y,z:(x,y,z)
    def wx(side):
        angle=math.pi*side*.5
        co=round(math.cos(angle));si=round(math.sin(angle))
        return lambda x,y,z:(x*co-y*si,x*si+y*co,z)
    shell=4.0
    def sash(a,b,c,d,depth,r,t,vertical,inside):
        # Keep the visible face and two reveals. Back and buried end caps
        # would add faces to every window without improving either camera.
        g.panel(a,b,c,d,depth,'paint',t)
        if vertical:
            for x,sg in ((a,-1),(b,1)):
                if sg==inside:g.face([t(x,r,c),t(x,depth,c),t(x,depth,d),t(x,r,d)],'paint',normal=t(sg,0,0))
        else:
            for z,sg in ((c,-1),(d,1)):
                if sg==inside:g.face([t(a,r,z),t(b,r,z),t(b,depth,z),t(a,depth,z)],'paint',normal=(0,0,sg))
    w=.647
    # Vertical sections are clipped at real reveals and projected at scan scale.
    for side in range(4):
        t=wx(side)
        cuts=(-2.53,0,2.53)
        cursor=-shell
        for x in cuts:
            g.quad_uv_world(cursor,x-w,0,5.46,shell,t)
            door=(x==0 and side%2==0)
            zs=[(.735,2.205),(3.39,4.835)] if not door else [(0,2.205),(3.39,4.835)]
            cursor_z=0.
            for z0,z1 in zs:
                g.quad_uv_world(x-w,x+w,cursor_z,z0,shell,t)
                cursor_z=z1
            g.quad_uv_world(x-w,x+w,cursor_z,5.46,shell,t)
            cursor=x+w
        g.quad_uv_world(cursor,shell,0,5.46,shell,t)
        # Low masonry plinth, shallow eaves fascia; the monolithic middle strip is omitted.
        groups=[(-4,-w),(w,4)] if side%2==0 else [(-4.,4.)]
        for a,b in groups:
            # Hard rising damp break at the plinth, no cross-corner coplanar blocks.
            g.panel(a,b,.0,.175,4.014,'stone',t)
            for xx,d0,d1 in ((a,4.0,4.014),(b,4.014,4.0)):
                g.face([t(xx,d0,0),t(xx,d1,0),t(xx,d1,.175),t(xx,d0,.175)],'stone')
            g.face([t(a,4.,.175),t(b,4.,.175),t(b,4.014,.175),t(a,4.014,.175)],'stone',normal=(0,0,1))
        for x in cuts:
            for i,(z0,z1) in enumerate(((.735,2.205),(3.39,4.835))):
                is_door=x==0 and side%2==0 and i==0
                if is_door:z0=0.0
                # Four sides of a physically deep opening, not a plate stuck to a full wall.
                recess=3.76 if is_door else 3.785
                for k,xx in enumerate((x-w,x+w)):
                    g.face([t(xx,recess,z0),t(xx,shell,z0),t(xx,shell,z1),t(xx,recess,z1)],'mortar',normal=t(1 if k==0 else -1,0,0))
                for zz,n in ((z0,1),(z1,-1)):
                    g.face([t(x-w,recess,zz),t(x+w,recess,zz),t(x+w,shell,zz),t(x-w,shell,zz)],'mortar',normal=(0,0,n))
                # Shape the soldier-course lintel by subtle angled cut faces around a single continuous shallow arch.
                steps=3
                for j in range(steps):
                    q=j/steps;k=(j+1)/steps
                    l=x-w-.05+q*(2*w+.10);r=x-w-.05+k*(2*w+.10)
                    zl=z1+.030+.05*math.sin(q*math.pi);zr=z1+.030+.05*math.sin(k*math.pi)
                    d=.011
                    g.face([t(l,4+d,zl),t(r,4+d,zr),t(r,4+d,zr+.115),t(l,4+d,zl+.115)],'arch',
                           [(q,0),(k,0),(k,.65),(q,.65)],normal=t(0,1,0))
                if is_door:
                    g.panel(x-.616,x+.616,.035,z1-.02,recess,'oak',t)
                    for xx in (-.60,.60):
                        g.box(x+xx-.035,x+xx+.035,recess-.014,recess+.046,.025,z1-.005,'paint',t)
                    g.box(x-.627,x+.627,recess-.02,recess+.046,z1-.06,z1,'paint',t)
                    g.box(x-.69,x+.69,3.75,4.11,0,.063,'stone',t)
                    for a,b,c,d in ((-.48,-.067,.26,1.038),(.067,.48,.26,1.038),(-.46,.46,1.338,1.94)):
                        g.panel(a,b,c,d,recess+.012,'glass' if c>1.3 else 'shade',t)
                    for x0 in (-.49,.49):
                        g.box(x0-.022,x0+.022,recess,recess+.037,1.29,1.97,'paint',t)
                    for zz in (1.29,1.97):
                        g.box(-.51,.51,recess,recess+.037,zz-.024,zz+.024,'paint',t)
                    g.box(.436,.478,recess,recess+.054,.98,1.109,'iron',t)
                    g.box(.446,.536,recess+.035,recess+.082,1.031,1.061,'iron',t)
                    # Existing shadow line becomes a shallow canopy attached to real timber brackets.
                    g.box(-.92,.92,3.99,4.16,2.36,2.49,'oak',t)
                    for xx in (-.71,.71):
                        g.box(xx-.055,xx+.055,3.99,4.12,2.13,2.43,'oak',t)
                        for a,b in ((xx-.049,xx+.049),):
                            A=t(a,4.029,2.20);B=t(a,4.61,2.361);C=t(a,4.61,2.41);D=t(a,4.029,2.275)
                            E=t(b,4.029,2.20);F=t(b,4.61,2.361);G=t(b,4.61,2.41);H=t(b,4.029,2.275)
                            for quad,N in (((A,B,C,D),t(-1,0,0)),((E,F,G,H),t(1,0,0)),((A,E,F,B),(0,0,-1)),((D,C,G,H),(0,0,1))):
                                g.face(quad,'oak',normal=N)
                    for zbase in (2.386,2.451):
                        g.face([t(-.97,4.0,zbase+.085),t(.97,4.0,zbase+.085),t(.97,4.78,zbase),t(-.97,4.78,zbase)],'slate' if zbase>2.4 else 'oak',normal=(0,0,1 if zbase>2.4 else -1))
                    for xx,n in ((-.97,-1),(.97,1)):
                        g.face([t(xx,4.,2.471),t(xx,4.78,2.386),t(xx,4.78,2.451),t(xx,4.,2.536)],'oak',normal=t(n,0,0))
                    g.panel(-.97,.97,2.386,2.451,4.78,'oak',t)
                    continue
                # Inset sealed glazing behind a continuous front frame and integrated meeting rail.
                g.panel(x-.585,x+.585,z0+.071,z1-.065,recess,'glass',t)
                for xx in (x-.606,x+.606):
                    sash(xx-.038,xx+.038,z0+.026,z1-.005,recess+.071,recess-.012,t,True,1 if xx<x else -1)
                for zz in (z0+.064,z1-.037):
                    sash(x-.568,x+.568,zz-.036,zz+.036,recess+.071,recess-.010,t,False,1 if zz<z0+.1 else -1)
                sash(x-.027,x+.027,z0+.096,z1-.070,recess+.042,recess,t,True,0)
                zz=z0+(z1-z0)*.64
                sash(x-.567,x+.567,zz-.024,zz+.024,recess+.062,recess,t,False,1)
                # Slope and chamfer a physically stone drip sill; old maximum projection maintained.
                u=x-.747;v=x+.747;bs=z0-.095;ts=z0+.061
                cross=[(3.98,bs+.02),(4.276,bs+.02),(4.31,bs+.041),(4.31,bs+.086),(4.291,bs+.109),(3.98,ts)]
                L=[t(u,d,z) for d,z in cross];R=[t(v,d,z) for d,z in cross]
                for j in range(len(L)):
                    k=(j+1)%len(L);g.face([R[j],L[j],L[k],R[k]],'stone')
                for end,n in ((L,t(-1,0,0)),(R,t(1,0,0))):
                    for j in range(1,len(L)-1):g.face([end[0],end[j],end[j+1]],'stone',normal=n)
    # Stock shallow end silhouette, now sealed gables. Preserve facade y=+/-4.
    for side in (0,2):
        t=wx(side)
        levels=[(x,5.46) for x in (-4.,-3.4,-1.70,0.,1.70,3.4,4.)]
        for (a,z),(b,zz) in zip(levels,levels[1:]):
            za=max(5.461,6.038-abs(a)*.151);zb=max(5.461,6.038-abs(b)*.151)
            g.face([t(a,4.,z),t(b,4.,zz),t(b,4.,zb),t(a,4.,za)],'brick',
                   [(x/1.7-math.floor((a+b)/3.4),q/1.7-3.) for x,q in ((a,z),(b,zz),(b,zb),(a,za))],
                   normal=t(0,1,0))
    roof_x=4.234;roof_y=4.28;peak=6.138;eave=peak-roof_x*.151
    # 1.5m scanned overlapping slate appearance, with simple actual fascia and continuous ridge.
    for sign in (-1,1):
        def slope(reach,d,z):return (sign*reach,z,peak-reach*.151)
        g.quad_uv_world(0,roof_x,-roof_y,roof_y,0.,slope,'slate',1.50)
        for side in (-1,1):
            y=side*roof_y
            g.face([(0,y,peak),(sign*roof_x,y,eave),(sign*roof_x,y,eave-.126),(0,y,peak-.126)],'oak',normal=(0,side,0))
            g.face([(0,side*4.,peak-.128),(sign*roof_x,side*4.,eave-.128),(sign*roof_x,y,eave-.128),(0,y,peak-.128)],'oak',normal=(0,0,-1))
        g.face([(sign*roof_x,-roof_y,eave),(sign*roof_x,roof_y,eave),(sign*roof_x,roof_y,eave-.129),(sign*roof_x,-roof_y,eave-.129)],'oak',normal=(sign,0,0))
    g.box(-.083,.083,-4.276,4.276,peak-.009,peak+.029,'iron',identity)
    # Existing chimney, flashed and capped to the original highest point.
    for side in range(4):
        t0=wx(side)
        t=lambda x,d,z:(t0(x,d,z)[0]+2.0,t0(x,d,z)[1]-2.35,z)
        g.quad_uv_world(-.351,.351,5.66,6.725,.351,t)
        g.panel(-.403,.403,6.725,6.845,.419,'stone',t)
        g.panel(-.374,.374,5.83,5.91,.372,'iron',t)
    g.box(1.58,2.42,-2.77,-1.93,6.79,6.875,'stone',identity)
    material=flat('Portable brick, stone, slate, timber and glass',(.48,.40,.33),.87)
    nt=material.node_tree;n=nt.nodes.new('ShaderNodeTexImage')
    n.image=bpy.data.images.load(atlas());n.image.pack()
    nt.links.new(n.outputs['Color'],nt.nodes.get('Principled BSDF').inputs['Base Color'])
    ob=g.object(material)
    print('HOUSE_TRIANGLES',sum(len(p.vertices)-2 for p in ob.data.polygons),flush=True)
    print('HOUSE_BOUNDS',*[tuple(round(fn(v[i] for v in g.verts),5) for i in range(3)) for fn in (min,max)],flush=True)
    return ob

if MODE!='baseline':
    ob=authored()
    if MODE in ('final','verified'):
        bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=path(ROOT,'assets','source','blender','buildings','bld_brick_field_house_v01.blend'),compress=True)
        bpy.ops.export_scene.gltf(filepath=path(ROOT,'assets','models','buildings','bld_brick_field_house_v01.glb'),use_selection=True,export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True)
    preview=ob.data.materials[0].node_tree
    tex=next(n for n in preview.nodes if n.type=='TEX_IMAGE')
    c=preview.nodes.new('ShaderNodeVertexColor');c.layer_name='WeatherTone'
    mix=preview.nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1.
    preview.links.new(tex.outputs['Color'],mix.inputs[1]);preview.links.new(c.outputs['Color'],mix.inputs[2])
    preview.links.new(mix.outputs['Color'],preview.nodes.get('Principled BSDF').inputs['Base Color'])
    render('house_'+MODE)
