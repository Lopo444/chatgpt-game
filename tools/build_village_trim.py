import bpy, sys, os, random, math, struct, zlib
from mathutils import Vector, Matrix
ROOT, OUT, MODE = sys.argv[sys.argv.index('--')+1:]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
def fn(*n): return os.path.join(*n)
def atlas():
    n=1024; img=bytearray(n*n*3); rng=random.Random(20932)
    palettes=((146,139,119),(112,80,53),(92,109,93),(106,87,52))
    grid=[rng.uniform(-1,1) for q in range(4096)]
    def noise(x,y,s):
        a=x/s; b=y/s; u=int(a);v=int(b);f=a-u;g=b-v
        f=f*f*(3-2*f);g=g*g*(3-2*g)
        return ((1-f)*((1-g)*grid[(u*5+v*63)%4096]+g*grid[(u*5+(v+1)*63)%4096])+
                 f*((1-g)*grid[((u+1)*5+v*63)%4096]+g*grid[((u+1)*5+(v+1)*63)%4096]))
    grain=[rng.uniform(-1,1) for q in range(n)]
    for y in range(n):
        for x in range(n):
            lane=x//256; k=x%256
            if lane==0:
                d=12*noise(k,y,55)+7*noise(k,y,17)+4*noise(k,y,5)+rng.gauss(0,2.2)
                if rng.random()<.016:d-=rng.uniform(6,22)
            elif lane in (1,2):
                warp=int(2.3*math.sin(y*.014+k*.1)+.7*math.sin(y*.03))
                d=grain[(k+warp)%1024]*(12 if lane==1 else 5)+5*noise(k,y,40)+3*noise(k,y,8)+rng.gauss(0,1.1)
                if lane==2 and (k<8 or k>247 or int(y/106)%2==1) and rng.random()<.045:d-=8
            else:
                d=4*noise(k,y,31)+3*noise(k,y,8)+rng.gauss(0,1.9)
            i=(x+y*n)*3
            img[i:i+3]=bytes([int(max(0,min(255,v+d))) for v in palettes[lane]])
    def chunk(tag,p):return struct.pack('>I',len(p))+tag+p+struct.pack('>I',zlib.crc32(tag+p)&0xffffffff)
    raw=b''.join(b'\0'+img[y*n*3:(y+1)*n*3] for y in range(n))
    p=fn(OUT,'village_trim_atlas.png')
    with open(p,'wb') as f:f.write(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',n,n,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,6))+chunk(b'IEND',b''))
    return p
def mat(name,c,rough=.82,img=None,tile=None):
    m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
    nt=m.node_tree; bs=nt.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*c,1);bs.inputs['Roughness'].default_value=rough
    if img:
        tx=nt.nodes.new('ShaderNodeTexImage');tx.image=bpy.data.images.load(img,check_existing=True);tx.image.pack()
        nt.links.new(tx.outputs[0],bs.inputs['Base Color'])
        if tile:
            coordinates=nt.nodes.new('ShaderNodeTexCoord');vm=nt.nodes.new('ShaderNodeVectorMath')
            vm.operation='SCALE';vm.inputs['Scale'].default_value=tile
            nt.links.new(coordinates.outputs['UV'],vm.inputs[0]);nt.links.new(vm.outputs[0],tx.inputs['Vector'])
    return m
def box(coll,name,center,dim,material,lane=None,bevel=0,tilt=0.):
    bpy.ops.mesh.primitive_cube_add(size=1,location=center)
    ob=bpy.context.object;ob.name=name;ob.dimensions=dim
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel>0:
        bevel_m=ob.modifiers.new('Worn arris','BEVEL');bevel_m.width=bevel;bevel_m.segments=1
        bpy.ops.object.modifier_apply(modifier=bevel_m.name)
    if tilt:ob.rotation_euler.x=tilt
    ob.data.materials.append(material)
    uv=ob.data.uv_layers.active.data
    for face in ob.data.polygons:
        n=face.normal
        for li in face.loop_indices:
            p=ob.data.vertices[ob.data.loops[li].vertex_index].co
            # Grain follows the long axis of stiles, rails and boards.
            if abs(n.z)>.55: sx,sy=p.x/dim[0],p.y/dim[1]
            elif abs(n.y)>.55:sx,sy=p.x/dim[0],p.z/dim[2]
            else:sx,sy=p.y/dim[1],p.z/dim[2]
            if lane is not None:
                if dim[0]>dim[1]*1.6 and abs(n.y)>.55:sx,sy=sy,sx
                uv[li].uv=(lane*.25+.012+(.5+sx)*.225,.06+(.5+sy)*.88)
            else:
                uv[li].uv=(.5+sx,.5+sy)
    if coll is not None:coll.append(ob)
    return ob
def pane(coll,name,p,w,h,material):
    x,y,z=p
    me=bpy.data.meshes.new(name)
    me.from_pydata([(x-w*.5,y-h*.5,z),(x+w*.5,y-h*.5,z),(x+w*.5,y+h*.5,z),(x-w*.5,y+h*.5,z)],[],[(0,1,2,3)])
    me.update();me.materials.append(material);me.uv_layers.new()
    for i,uv in enumerate([(0,0),(1,0),(1,1),(0,1)]):me.uv_layers.active.data[i].uv=uv
    ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob);coll.append(ob)
    return ob
def merge(names,label):
    bpy.ops.object.select_all(action='DESELECT')
    for x in names:x.select_set(True)
    bpy.context.view_layer.objects.active=names[0]
    bpy.ops.object.join(); ob=bpy.context.object
    # Exported prototypes have their origins at the geometric attachment plane.
    bpy.context.scene.cursor.location=(0,0,0)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR',center='MEDIAN')
    ob.name=label;ob.data.name=label
    return ob
def templates(texture):
    stonewood=mat('TrimAtlas',(.34,.27,.18),.82,texture)
    glass=mat('RecessedGlass',(.085,.13,.14),.33)
    door=[]; window=[]
    def trim(c,name,pos,size,lane,bevel=0,tilt=0):return box(c,name,pos,size,stonewood,lane,bevel,tilt)
    for s in (-1,1):
        trim(window,'Limestone jamb',(s*.723,0,-.037),(.15,1.484,.25),0,.013)
        trim(window,'Painted sash stile',(s*.624,.015,-.138),(.095,1.402,.08),2)
    trim(window,'Limestone lintel',(0,.812,-.027),(1.61,.151,.26),0,.013)
    trim(window,'Spalled sloping sill',(0,-.793,.044),(1.71,.128,.405),0,.014,-.13)
    trim(window,'Sill drip edge',(0,-.854,.184),(1.65,.038,.07),0)
    for y in (-.655,.663):
        trim(window,'Painted sash rail',(0,y,-.138),(1.20,.113,.08),2)
    trim(window,'Meeting rail',(0,.071,-.13),(1.183,.060,.075),2)
    trim(window,'Muntin',(0,.003,-.137),(.041,1.235,.068),2)
    for x in (-.319,.319):
        for yy,hh in ((-.299,.63),(.364,.56)):
            pane(window,'Independent dark inset pane',(x,yy,-.161),.58,hh,glass)
    for s in (-1,1):
        for k,(yy,hh) in enumerate(((-.819,.50),(-.23,.654),(.575,.93))):
            trim(door,'Dressed jamb course',(s*(.719+(.008 if k==1 else 0)),yy,-.04),(.21,hh-.011,.275),0,.013)
        trim(door,'Old oak stop',(s*.576,-.005,-.17),(.11,2.23,.077),1)
    trim(door,'Single limestone lintel',(0,1.145,-.025),(1.64,.205,.314),0,.016)
    trim(door,'Oak head stop',(0,1.001,-.156),(1.14,.095,.087),1)
    trim(door,'Worn slab threshold',(0,-1.075,.105),(1.61,.11,.469),0,.014,-.045)
    trim(door,'Recessed oak door leaf',(0,-.047,-.203),(1.096,1.953,.082),1)
    for x in [-.36,-.18,0,.18,.36]:
        trim(door,'Vertical inset tongue and groove board',(x,-.363,-.148),(.169,1.24,.03),1)
    for x in [-.46,.46]:
        trim(door,'Outer framing stile',(x,-.06,-.129),(.106,1.924,.055),1)
    for y in [-.91,-.03,.88]:
        trim(door,'Framing rail',(0,y,-.128),(.84,.13,.054),1)
    trim(door,'Upper dark timber border',(0,.468,-.143),(.716,.682,.048),1)
    pane(door,'Small inset transom panel',(0,.468,-.100),.587,.559,glass)
    trim(door,'Transom vertical muntin',(0,.468,-.084),(.032,.57,.037),1)
    trim(door,'Transom meeting rail',(0,.468,-.084),(.587,.032,.037),1)
    trim(door,'Forged bronze backplate',(.409,-.22,-.091),(.063,.145,.025),3)
    trim(door,'Short forged latch handle',(.383,-.209,-.062),(.096,.025,.058),3,.004)
    for y in (-.70,.74): trim(door,'Dark hinge plate',(-.444,y,-.09),(.091,.035,.033),3)
    for step in range(3):
        trim(door,'Set-back stone step',(0,-1.305+step*.10,.66-step*.20),(1.72,.12,.32),0,.01)
    trim(door,'Existing shallow protective hood',(0,1.42,.41),(1.92,.116,1.11),1,.009,.13)
    for x in (-.734,.734):
        trim(door,'Eave post plate',(x,1.18,.065),(.075,.23,.073),1)
        trim(door,'Supported hood knee brace',(x,1.253,.345),(.088,.083,.67),1,0,-.42)
    trim(door,'Sloped hood front drip',(0,1.374,.907),(1.92,.095,.055),1)
    return merge(door,'VillageDoorway'),merge(window,'VillageWindow')
def shell(proto=None):
    wall=mat('Existing MERIDIAN brick proxy',(.36,.28,.18),.87,fn(ROOT,'assets','textures','field_materials','brick_color.jpg'),2.9)
    roof=mat('Existing MERIDIAN tile proxy',(.29,.13,.086),.84,fn(ROOT,'assets','textures','field_materials','clay_tile_color.jpg'),2.4)
    base=mat('Old stained plinth',(.19,.16,.135)); dark=mat('Previous flat trim',(.09,.056,.035)); lintel=mat('Previous flat lintel',(.31,.27,.21));glass=mat('Previous flat glass',(.055,.091,.112),.47); shutter=mat('Old wood shutter',(.133,.198,.168))
    box(None,'Plinth',(0,0,-.1),(8.05,8.05,.94),base)
    painted = next((m for m in proto[1].data.materials if m.name.startswith('TrimAtlas')),None) if proto else None
    for side in (-1,1):
        box(None,'Roof slide',(0,side*2.12,4.72),(8.68,4.97,.2),roof,tilt=side*-.51)
        box(None,'Eave beam',(0,side*4.23,3.51),(8.68,.17,.18),dark)
        # Side gable surfaces keep the review shell identical in both passes.
        foot=3.66 if proto else 3.62
        p=[(side*4,-4,foot),(side*4,0,5.91),(side*4,4,foot)]
        me=bpy.data.meshes.new('Reference gable');me.from_pydata(p,[],[(0,1,2)]);me.update()
        ob=bpy.data.objects.new('Reference gable',me);bpy.context.collection.objects.link(ob);me.materials.append(wall)
        uv=me.uv_layers.new()
        for i,(a,b) in enumerate([(0,0),(.5,1),(1,0)]):uv.data[i].uv=(a,b)
    box(None,'Roof ridge',(0,0,5.94),(8.76,.26,.18),roof)
    box(None,'Chimney',(1.75,-1.2,5.35),(.58,.65,2.4),base)
    box(None,'Chimney cap',(1.75,-1.2,6.61),(.72,.78,.14),dark)
    def face_box(name,pos,dims,m,angle,tilt=0):
        ob=box(None,name,pos,dims,m,tilt=tilt)
        q=Matrix.Rotation(angle,4,'Z')
        ob.matrix_world=q@Matrix.Translation(Vector(pos))@Matrix.Rotation(tilt,4,'X')
    for face in range(4):
        angle=face*math.pi*.5
        def patch(l,r,b,t):
            if r-l<=.0001 or t-b<=.0001:return
            q=Matrix.Rotation(angle,4,'Z')
            points=[(l,-4,b),(r,-4,b),(r,-4,t),(l,-4,t)]
            me=bpy.data.meshes.new('Reference wall segment')
            me.from_pydata([q@Vector(p) for p in points],[],[(0,1,2,3)])
            me.update();me.materials.append(wall);uv=me.uv_layers.new()
            for i,p in enumerate(points):uv.data[i].uv=(p[0]/8+.5,(p[2]-.26)/3.4)
            ob=bpy.data.objects.new('Existing brick with continuous wall UV',me)
            bpy.context.collection.objects.link(ob)
        if not proto:patch(-4,4,.26,3.66)
        last=-4.
        for x in (-2.43,0,2.43):
            door=(x==0 and face%2==0)
            if proto:
                vector=Vector((x,-4,1.33 if door else 1.92))
                letter=proto[0 if door else 1]
                slot=letter.copy();slot.data=letter.data
                bpy.context.collection.objects.link(slot)
                slot.matrix_world=Matrix.Rotation(angle,4,'Z')@Matrix.Translation(vector)@Matrix.Rotation(math.pi/2,4,'X')
                half=.61 if door else .676
                bottom=.265 if door else 1.188; top=2.43 if door else 2.67

                patch(last,x-half,.26,3.66);patch(x-half,x+half,.26,bottom);patch(x-half,x+half,top,3.66)
                last=x+half
            elif door:
                face_box('Old flat doorway surround',(0,-4.04,1.37),(1.51,.14,2.46),lintel,angle)
                face_box('Old flat door',(0,-4.13,1.33),(1.23,.095,2.34),dark,angle)
                face_box('Old rectangular door glazing',(0,-4.191,1.88),(.89,.03,.83),glass,angle)
                face_box('Old handle',(.40,-4.22,1.14),(.19,.09,.05),lintel,angle)
                for step in range(3):face_box('Old steps',(0,-4.67+step*.25,step*.105),(1.74,.32,.15),lintel,angle)
                face_box('Old door hood',(0,-4.41,2.75),(1.94,1.12,.13),roof,angle,.13)
            else:
                face_box('Old flat trim',(x,-4.04,1.92),(1.55,.13,1.68),lintel,angle)
                face_box('Old square glaze',(x,-4.12,1.92),(1.33,.06,1.46),glass,angle)
                face_box('Old vertical bar',(x,-4.18,1.92),(.055,.04,1.46),dark,angle)
                face_box('Old crossbar',(x,-4.18,2.21),(1.35,.04,.06),dark,angle)
                face_box('Old sill',(x,-4.16,1.07),(1.68,.34,.12),base,angle)
            if not door:
                for side in (-1,1):
                    if painted:
                        ob=box(None,'Retained painted shutter',(x+side*.99,-4.10,1.93),(.36,.095,1.72),painted,2,.008)
                        ob.matrix_world=Matrix.Rotation(angle,4,'Z')@Matrix.Translation(Vector((x+side*.99,-4.10,1.93)))
                    else:
                        face_box('Retained shutter',(x+side*.99,-4.10,1.93),(.36,.095,1.72),shutter,angle)
        if proto:patch(last,4.,.26,3.66)
    if proto:
        for p in proto:p.hide_render=True
def render(label):
    def point(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
    ground=mat('Quiet grass',(.17,.20,.115),.97)
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.1));bpy.context.object.data.materials.append(ground)
    sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=14;sc.cycles.use_denoising=True
    sc.render.threads_mode='FIXED';sc.render.threads=2;sc.render.resolution_x=1920;sc.render.resolution_y=1080;sc.render.resolution_percentage=100
    sc.world=bpy.data.worlds.new('Reference sky');sc.world.use_nodes=True;sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.52,.60,.72,1);sc.world.node_tree.nodes['Background'].inputs[1].default_value=.51
    bpy.ops.object.light_add(type='SUN',location=(7,-10,13));ob=bpy.context.object;ob.data.energy=2.6;ob.data.angle=.12;point(ob,(0,0,1))
    bpy.ops.object.camera_add();cam=bpy.context.object;sc.camera=cam
    for name,pos,target,lens in [('eye',(7.8,-13,1.72),(0,-1.42,2.55),37),('rts',(11,-16,13),(0,0,1.92),42),('detail',(2.0,-8.5,1.67),(1.14,-4,1.48),42)]:
        cam.location=pos;cam.data.lens=lens;point(cam,target)
        sc.render.filepath=fn(OUT,label+'_'+name+'.png'); bpy.ops.render.render(write_still=True)
if MODE=='baseline':
    shell();render('trim_base')
elif MODE=='review':
    sample=templates(atlas());shell(sample);render('trim_verified')
else:
    proto=templates(atlas())
    bpy.ops.object.select_all(action='DESELECT')
    for p in proto:
        p.select_set(True)
        print('TRIM MESH',p.name,len(p.data.vertices),sum(len(q.vertices)-2 for q in p.data.polygons),len(p.data.materials),flush=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=fn(ROOT,'assets','source','blender','buildings','bld_village_trim_v01.blend'),compress=True)
    bpy.ops.export_scene.gltf(filepath=fn(ROOT,'assets','models','buildings','bld_village_trim_v01.glb'),use_selection=True,export_format='GLB',export_yup=False)
    # The prototypes use x across, y up, z outward, matching Godot directly.
    shell(proto);render('trim_final')
