extends RefCounted
## Integrity is the only saved state. Reconstruct the same damaged corner on restore.
static func apply(entry: Dictionary, fx) -> void:
    var shell: Node3D = entry.node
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
    var bounds: Vector3 = shell.find_children("*","CollisionShape3D",false,false)[0].shape.size
    var center := shell.global_position + bounds*Vector3(0.43,0.71,0.48)
    var radius: float = minf(bounds.x,bounds.z)*[0.0,0.29,0.49][stage]
    for paint in shell.get_meta("damage_paints"):
        paint.set_shader_parameter("damage",1.0-hp/100.0)
        paint.set_shader_parameter("corner",center)
        paint.set_shader_parameter("breach",radius)
    if stage==0 or shell.get_meta("broken_stage",0)==stage:
        return
    shell.set_meta("broken_stage",stage)
    var fragments = shell.get_node_or_null("Spall")
    if not fragments:
        fragments = scatter()
        fragments.name = "Spall"
        shell.add_child(fragments)
        fragments.position = bounds*Vector3(.39,0,.56)
    fragments.scale = Vector3.ONE*(1.0 if stage==1 else 1.55)
    if fx:
        fx.burst(center,false)

static func scatter() -> MultiMeshInstance3D:
    var chunks := MultiMeshInstance3D.new()
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_colors = true
    var brick := BoxMesh.new()
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.roughness = .96
    brick.material = mat
    batch.mesh = brick
    batch.instance_count = 64
    for i in 64:
        var d := pow(float(i)/64.0,1.3)
        var a := i*2.39996
        var scale_factor := .16+.2*absf(sin(i*9.3))
        var b := Basis.from_euler(Vector3(sin(a),a,cos(a))).scaled(Vector3(1,.54,.85)*scale_factor)
        var pos := Vector3(cos(a)*d*1.55,.085+.36*pow(1.-d,4),sin(a)*d*1.1)
        batch.set_instance_transform(i,Transform3D(b,pos))
        batch.set_instance_color(i,Color(.44,.401,.35).darkened(.5*absf(cos(a))))
    chunks.multimesh = batch
    return chunks
