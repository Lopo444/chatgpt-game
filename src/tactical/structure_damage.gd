extends RefCounted
## Integrity and a signed local corner reconstruct all component proxies.
static func apply(entry: Dictionary, fx) -> void:
    var shell: Node3D = entry.node
    preload("res://src/tactical/generation/farmhouse_shadow_depth.gd").restore(shell)
    var hp: int = entry.garrison.integrity
    var stage := 2 if hp<=30 else (1 if hp<=65 else 0)
    if not shell.has_meta("damage_paints"):
        var paints: Array[ShaderMaterial] = []
        for mesh in shell.find_children("*","MeshInstance3D",true,false):
            if not mesh.mesh:
                continue
            if mesh.material_override is ShaderMaterial:
                if not paints.has(mesh.material_override):
                    paints.append(mesh.material_override)
                continue
            for i in mesh.mesh.get_surface_count():
                var original = mesh.get_active_material(i)
                if original is StandardMaterial3D:
                    var paint := ShaderMaterial.new()
                    paint.shader = preload("res://src/tactical/generation/facade.gdshader")
                    paint.set_shader_parameter("paint",original.albedo_texture)
                    paint.set_shader_parameter("tint",original.albedo_color)
                    if mesh.material_override:
                        mesh.material_override = paint
                    else:
                        mesh.set_surface_override_material(i,paint)
                    paints.append(paint)
        shell.set_meta("damage_paints",paints)
    var quadrant: Vector2 = entry.get("quadrant",Vector2.ONE)
    var size: Vector3 = shell.find_children("*","CollisionShape3D",false,false)[0].shape.size
    var regional = shell.get_node_or_null("RegionalShell")
    var eaves: float = {"brick":3.66,"farm":3.66,"barn":4.5,"apartments":6.,"works":6.}.get(shell.get_meta("architecture",""),6.4)
    var ceiling := size.y*eaves/6.4
    var cut := Vector3(-size.x*.08, ceiling*.76 if stage==1 else size.y*2., -size.z*.06)
    var transform := shell.global_transform.affine_inverse()
    transform = Transform3D(Basis.from_scale(Vector3(quadrant.x,1.,quadrant.y)),Vector3.ZERO)*transform
    for paint in shell.get_meta("damage_paints"):
        paint.set_shader_parameter("damage",1.0-hp/100.0)
        paint.set_shader_parameter("breach",float(stage))
        paint.set_shader_parameter("local_cut",transform)
        paint.set_shader_parameter("cut_limit",cut)
    if stage==0 or shell.get_meta("broken_stage",0)==stage:
        return
    shell.set_meta("broken_stage",stage)
    # Same signed corner, floor and lintel for physics, pathing and fire.
    var whole: CollisionShape3D = shell.find_children("*","CollisionShape3D",false,false)[0]
    whole.disabled = true
    var boxes := {}
    var half := size*.5
    boxes["WestSupport"] = AABB(Vector3(-half.x,0,-half.z),Vector3(half.x+cut.x,size.y,size.z))
    boxes["RearWall"] = AABB(Vector3(cut.x,0,-half.z),Vector3(half.x-cut.x,size.y,half.z+cut.z))
    if stage==1:
        boxes["Lintel"] = AABB(Vector3(cut.x,cut.y,cut.z),Vector3(half.x-cut.x,size.y-cut.y,half.z-cut.z))
    else:
        entry.garrison.blocked = 0 if quadrant.y>0 else 1
        var old = shell.get_node_or_null("Lintel")
        if old:
            old.disabled = true
            old.get_child(0).hide()
    entry.pieces = boxes
    entry.cut_transform = transform
    for key in boxes:
        if shell.has_node(key):
            continue
        var box: AABB = boxes[key]
        var proxy := CollisionShape3D.new()
        proxy.name = key
        proxy.shape = BoxShape3D.new()
        proxy.shape.size = box.size
        proxy.position = box.get_center()*Vector3(quadrant.x,1.,quadrant.y)
        shell.add_child(proxy)
        # Cap exposed interiors, inset behind the existing facade.
        var inner := MeshInstance3D.new()
        inner.mesh = BoxMesh.new()
        var depth := ceiling-box.position.y
        inner.mesh.size = Vector3(box.size.x-.2,depth-.08,box.size.z-.2)
        inner.position.y = (depth-box.size.y)*.5
        var plaster := StandardMaterial3D.new()
        plaster.albedo_color = Color("554739")
        plaster.roughness = 1.
        if regional:
            var finish = regional.material_override.duplicate()
            finish.set_shader_parameter("breach",0.)
            finish.set_shader_parameter("damage",.87)
            inner.material_override = finish
        else:
            inner.material_override = plaster
        proxy.add_child(inner)
    var fragments = shell.get_node_or_null("Spall")
    if not fragments:
        fragments = scatter(entry.node.get_meta("architecture","brick"))
        fragments.name = "Spall"
        shell.add_child(fragments)
    fragments.position = size*Vector3(quadrant.x*(.31 if stage==1 else .12),0,quadrant.y*.46)
    fragments.scale = Vector3.ONE*(1. if stage==1 else 1.58)
    entry.cover.damage_factor = .84 if stage==1 else .95
    entry.cover.influence = entry.radius*.7
    entry.cover.position = shell.to_global(shell.get_node("WestSupport").position)
    if fx:
        fx.burst(fragments.global_position+Vector3.UP,false)

static func segment(entry: Dictionary, a: Vector3,b: Vector3) -> float:
    var frame: Transform3D = entry.cut_transform
    var origin := frame*a
    var nearest := INF
    for box in entry.pieces.values():
        if box.has_point(origin):
            return 0.
        var hit = box.intersects_segment(origin,frame*b)
        if hit!=null:
            nearest = minf(nearest,origin.distance_to(hit))
    return nearest

static func occupies(entry: Dictionary,p: Vector3,clearance: float) -> bool:
    var local: Vector3 = entry.cut_transform*p
    local.y = 1.
    for key in entry.pieces:
        if key!="Lintel" and entry.pieces[key].grow(clearance).has_point(local):
            return true
    return false

static func fragment(flat := false, splinter := false) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var top := Vector3(-.21,.38,.16)
    var foot := Vector3(.18,-.26,-.14)
    for i in 7:
        var pair := []
        for k in [i,(i+1)%7]:
            var a: float = TAU*k/7.
            pair.append(Vector3(cos(a)*(.52+.19*cos(3.*a)),sin(5.*a)*.1,sin(a)*.51))
        for p in [top,pair[0],pair[1],foot,pair[1],pair[0]]:
            st.add_vertex(p*(Vector3(2.8,.23,.23) if splinter else Vector3(1.,.31 if flat else 1.,.88)))
    st.generate_normals()
    return st.commit()

static func scatter(kind := "brick") -> MultiMeshInstance3D:
    var chunks := MultiMeshInstance3D.new()
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = true
    var brick := fragment(false,kind=="barn")
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.roughness = .96
    brick.surface_set_material(0,mat)
    batch.mesh = brick
    var color := Color("9a6145") if kind in ["brick","apartments"] else Color("938778")
    if kind=="barn":
        color = Color("775034")
    batch.instance_count = 64
    for i in 64:
        var d := pow(float(i)/64.0,1.3)
        var a := i*2.39996
        var scale_factor := .23+.31*absf(sin(i*9.3))
        var b := Basis.from_euler(Vector3(sin(a),a,cos(a))).scaled(Vector3(1,.54,.85)*scale_factor)
        var pos := Vector3(cos(a)*d*1.55,.092+.46*pow(1.-d,3),sin(a)*d*1.1)
        batch.set_instance_transform(i,Transform3D(b,pos))
        batch.set_instance_color(i,color.darkened(.5*absf(cos(a))))
    chunks.visibility_range_end = 155.
    chunks.multimesh = batch
    return chunks
