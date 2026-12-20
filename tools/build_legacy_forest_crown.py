import bpy, math, os, random, sys
from mathutils import Vector
ROOT, OUT, MODE=sys.argv[sys.argv.index('--')+1:]
def path(*p):return os.path.join(*p)
bpy.ops.wm.read_factory_settings(use_empty=True)

def flat(label,rgb,rough=1.):
    m=bpy.data.materials.new(label);m.use_nodes=True
    nodes=m.node_tree.nodes;principled=nodes.get('Principled BSDF')
    principled.inputs['Base Color'].default_value=(*rgb,1)
    principled.inputs['Roughness'].default_value=rough
    return m

def tint_material(palette,layer):
    m=flat('Runtime opaque pine finish (staged)',palette)
    nt=m.node_tree;n=nt.nodes.new('ShaderNodeVertexColor');n.layer_name=layer
    mix=nt.nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1.
    mix.inputs[2].default_value=(*palette,1.)
    nt.links.new(n.outputs['Color'],mix.inputs[1])
    nt.links.new(mix.outputs['Color'],nt.nodes.get('Principled BSDF').inputs['Base Color'])
    return m

def load_stock():
    bpy.ops.import_scene.gltf(filepath=path(ROOT,'assets','models','terrain','ter_crown_v01.glb'))
    ob=next(o for o in bpy.context.scene.objects if o.type=='MESH')
    ob.data.calc_loop_triangles()
    bounds=[tuple(round(fn(v.co[i] for v in ob.data.vertices),6) for i in range(3)) for fn in (min,max)]
    print('STOCK',ob.name,len(ob.data.materials),len(ob.data.loop_triangles),bounds,flush=True)
    return ob

def terrain_z(x,y):
    return .045*math.sin(x*.35)+.082*math.cos(y*.31)+.013*y

def stand(template):
    scene=bpy.context.scene
    # Fixed illustration stand: exact trunk sizes, offsets and palette from far spruce.
    # Relative roots, scale and yaw are fixed between before/after renders.
    branch_finish=tint_material((.55,.64,.48),template.data.color_attributes.active_color.name)
    template.data.materials.clear();template.data.materials.append(branch_finish)
    trunk_finish=flat('Stock spruce proxy bark',(.20,.15,.10))
    stem=[]
    for z,r in ((0,.28),(4.8,.14)):
        stem.extend((r*math.cos(j*math.tau/6),r*math.sin(j*math.tau/6),z) for j in range(6))
    faces=[(i,(i+1)%6,(i+1)%6+6,i+6) for i in range(6)]
    faces+=[tuple(range(5,-1,-1)),tuple(range(6,12))]
    trunk_mesh=bpy.data.meshes.new('Runtime six-sided far trunk');trunk_mesh.from_pydata(stem,[],faces);trunk_mesh.update()
    trunk_mesh.materials.append(trunk_finish)
    rng=random.Random(42084)
    points=[(-5.1,-4.4),(1.1,-3.9),(6.7,-1.95),(-10.3,-.4),(-3.0,.5),(3.6,1.0),
            (9.5,2.5),(-8.3,4.8),(-2.9,4.7),(2.0,5.4),(6.8,6.5),(-11.4,9.2),
            (-6.0,9.5),(-.1,9.55),(4.26,10.3),(10.22,10.4),(-6.6,15.1),(-.9,14.4),(5.5,14.6)]
    for i,(x,y) in enumerate(points):
        yaw=rng.uniform(-math.pi,math.pi);s=rng.uniform(.84,1.14);sz=rng.uniform(.86,1.20)
        base=terrain_z(x,y)
        trunk=bpy.data.objects.new('Trunk proxy '+str(i),trunk_mesh);scene.collection.objects.link(trunk)
        trunk.location=(x,y,base);trunk.rotation_euler.z=yaw;trunk.scale=(s,s,sz)
        top=bpy.data.objects.new('Opaque spruce proxy '+str(i),template.data);scene.collection.objects.link(top)
        top.location=(x,y,base+5.3*sz);top.rotation_euler.z=yaw;top.scale=(s,s,sz)
    bpy.data.objects.remove(template,do_unlink=True)
    ground=flat('Quiet forest earth and moss reference',(.168,.181,.118))
    n=ground.node_tree.nodes;noise=n.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=1.8
    tex=n.new('ShaderNodeTexCoord')
    ground.node_tree.links.new(tex.outputs['Object'],noise.inputs['Vector'])
    ramp=n.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].color=(.104,.121,.071,1)
    ramp.color_ramp.elements[1].color=(.204,.214,.153,1)
    ground.node_tree.links.new(noise.outputs['Fac'],ramp.inputs['Fac'])
    ground.node_tree.links.new(ramp.outputs['Color'],n.get('Principled BSDF').inputs['Base Color'])
    vertices=[(i*3,j*3,terrain_z(i*3,j*3)-.014) for j in range(-25,26) for i in range(-25,26)]
    faces=[(j*51+i,j*51+i+1,(j+1)*51+i+1,(j+1)*51+i) for j in range(50) for i in range(50)]
    gm=bpy.data.meshes.new('Staged forest floor');gm.from_pydata(vertices,[],faces);gm.update()
    gob=bpy.data.objects.new('Staged forest floor',gm);scene.collection.objects.link(gob);gm.materials.append(ground)
    for p in gm.polygons:p.use_smooth=True

def render(prefix):
    def point(ob,to):ob.rotation_euler=(Vector(to)-ob.location).to_track_quat('-Z','Y').to_euler()
    scene=bpy.context.scene
    scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=10;scene.cycles.use_denoising=True
    scene.render.threads_mode='FIXED';scene.render.threads=2
    scene.render.resolution_x=1920;scene.render.resolution_y=1080;scene.render.resolution_percentage=100
    scene.world=bpy.data.worlds.new('Reference sky');scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes['Background'];bg.inputs[0].default_value=(.60,.68,.78,1);bg.inputs[1].default_value=.64
    bpy.ops.object.light_add(type='SUN',location=(-10,-9,18));sun=bpy.context.object;sun.data.energy=2.2;sun.data.angle=.18;point(sun,(0,2,1))
    bpy.ops.object.camera_add();cam=bpy.context.object;scene.camera=cam
    for shot,loc,at,lens in [('edge',(5.,-21.3,1.68),(0,2.2,4.05),31),
                             ('tactical',(22.,-22.,25.),(0.,5.0,3.6),39),
                             ('overhead',(6.3,4.9,37.5),(0,5,0),45)]:
        cam.location=loc;point(cam,at);cam.data.lens=lens
        scene.render.filepath=path(OUT,prefix+'_'+shot+'.png')
        bpy.ops.render.render(write_still=True)

if MODE=='baseline':
    stock=load_stock();stand(stock);render('crown_before')

BOUNDS=((-1.770342,2.08),(-2.077736,1.835654),(-2.365,2.605))
def authored():
    rng=random.Random(72148)
    points=[];faces=[];colors=[];smooth=[]
    def add(p,color):
        points.append(tuple(min(BOUNDS[k][1],max(BOUNDS[k][0],p[k])) for k in range(3)))
        colors.append(tuple(min(.70,max(.09,x)) for x in color)+(1.,))
        return len(points)-1
    def tri(a,b,c,soft=True):
        p,q,r=(Vector(points[i]) for i in (a,b,c))
        if (q-p).cross(r-p).length_squared>1e-11:
            faces.append((a,b,c));smooth.append(soft)
    # Narrow irregular central foliage; surrounding branches determine the
    # outer silhouette. A broad cone would fill the intentional gaps.
    center=[(-2.17,.32,.05,-.015),(-1.63,.62,.055,.04),(-1.01,.51,-.04,.02),
            (-.30,.57,-.065,.025),(.51,.33,-.08,.035),(1.30,.31,-.12,.09),(2.09,.15,-.145,.12)]
    rings=[]
    base=(.266,.416,.253)
    for j,(z,r,cx,cy) in enumerate(center):
        ring=[]
        for i in range(9):
            q=i*math.tau/9+j*.22
            rr=r*rng.uniform(.70,1.26)
            p=(cx+rr*math.cos(q),cy+rr*math.sin(q),z+rng.uniform(-.19,.19))
            c=(base[0]+rng.uniform(-.020,.025)+.011*j,base[1]+rng.uniform(-.028,.032)+.009*j,base[2]+rng.uniform(-.025,.023)+.003*j)
            ring.append(add(p,c))
        rings.append(ring)
    foot=add((.0,.0,-2.26),(.269,.397,.238))
    tip=add((-.087,.127,2.605),(.405,.541,.305))
    for i in range(9):
        nxt=(i+1)%9
        tri(foot,rings[0][nxt],rings[0][i])
        for j in range(len(rings)-1):
            a,b=rings[j][i],rings[j][nxt];c,d=rings[j+1][i],rings[j+1][nxt]
            tri(a,b,c);tri(b,d,c)
        tri(rings[-1][i],rings[-1][nxt],tip)
    def spray(angle,length,height,width,wing,pin=None):
        c=math.cos(angle);s=math.sin(angle)
        shift=rng.uniform(-.14,.15)
        # Low and lopsided branch; silhouette has distinct shoulder and tip.
        # Left and right can fork at different depths and no rim is a flat shelf.
        shape=[(.09,-.23,.13),(.30,-.75,.10),(.51,-1.08,-.036),(.79,-.43,-.115),
               (1.00,.04,-.257+wing),(.84,.37,-.218),(.53,.97,-.072),(.28,.67,.073)]
        rim=[]
        light=rng.uniform(-.042,.037)
        leaf=(.339+light,.499+light,.285+.46*light)
        for i,(t,k,z) in enumerate(shape):
            lateral=k*width+rng.uniform(-.058,.055)*(1.-t)+shift*t
            zz=height+z+rng.uniform(-.100,.077)+.075*math.sin(t*4.8+shift*9.5)
            if i in (1,6):zz+=rng.uniform(-.065,.095)
            p=(length*t*c-lateral*s,length*t*s+lateral*c,zz)
            if i==4 and pin:p=(pin[0],pin[1],pin[2] if pin[2] is not None else zz)
            grain=rng.uniform(-.020,.025)+.032*t
            rim.append(add(p,(leaf[0]+grain,leaf[1]+grain*.9,leaf[2]+grain*.54)))
        mid=.45*length
        dorsal=add((mid*c-shift*s,mid*s+shift*c,height+rng.uniform(.094,.163)),
                   (leaf[0]+.040,leaf[1]+.047,leaf[2]+.027))
        hidden=add((mid*.88*c+shift*s,mid*.88*s-shift*c,height-rng.uniform(.046,.116)),
                   (leaf[0]-.073,leaf[1]-.083,leaf[2]-.049))
        for j in range(len(rim)):
            k=(j+1)%len(rim)
            tri(rim[j],rim[k],dorsal)
            tri(rim[k],rim[j],hidden)
    # These four tips preserve matching signed old extrema and lowest foliage.
    pinned=[(0.,2.08,-1.15,.53,.033,(2.08,-.025,None)),
            (math.pi*.5,1.835654,-.93,.53,-.015,(-.09,1.835654,None)),
            (math.pi,1.770342,-1.34,.57,.032,(-1.770342,-.11,None)),
            (math.pi*1.5,2.077736,-1.61,.48,-.014,(.06,-2.077736,-2.365))]
    for spec in pinned:spray(*spec)
    whorls=[(-1.41,1.41,.44,3,.60),(-.82,1.40,.46,5,.22),(-.17,1.26,.39,4,.65),
            (.45,1.05,.34,4,.11),(1.12,.79,.28,3,.78),(1.73,.55,.198,3,.40)]
    for j,(level,r,w,n,phase) in enumerate(whorls):
        for i in range(n):
            yaw=i*math.tau/n+phase+rng.uniform(-.36,.36)
            reach=r*rng.uniform(.81,1.21)
            height=level+rng.uniform(-.36,.31)+.105*math.sin(yaw*2.4+j)
            spray(yaw,reach,height,w*rng.uniform(.76,1.23),rng.uniform(-.087,.10))
    mesh=bpy.data.meshes.new('Crown');mesh.from_pydata(points,[],faces);mesh.update()
    layer=mesh.color_attributes.new(name='Field',type='BYTE_COLOR',domain='POINT')
    for i,value in enumerate(colors):layer.data[i].color_srgb=value
    for p in mesh.polygons:p.use_smooth=smooth[p.index]
    material=flat('Opaque foliage vertex finish',(1.,1.,1.))
    nt=material.node_tree;vc=nt.nodes.new('ShaderNodeVertexColor');vc.layer_name='Field'
    nt.links.new(vc.outputs['Color'],nt.nodes.get('Principled BSDF').inputs['Base Color'])
    material.diffuse_color=(1.,1.,1.,1.);material.roughness=1.;material.use_backface_culling=True
    mesh.materials.append(material)
    ob=bpy.data.objects.new('Crown',mesh);bpy.context.collection.objects.link(ob)
    print('CROWN',len(faces),'triangles',*[tuple(round(fn(v[i] for v in points),6) for i in range(3)) for fn in (min,max)],flush=True)
    return ob

if MODE!='baseline':
    ob=authored()
    if MODE in ('final','verified','asset_only'):
        bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=path(ROOT,'assets','source','blender','terrain','ter_crown_opaque_v01.blend'),compress=True)
        bpy.ops.export_scene.gltf(filepath=path(ROOT,'assets','models','terrain','ter_crown_opaque_v01.glb'),use_selection=True,export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True)
    if MODE!='asset_only':
        stand(ob)
        render('crown_'+MODE)
