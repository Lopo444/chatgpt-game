extends RefCounted
## Cosmetic overlays only. Retain source UVs, normal maps, AO and roughness maps.
static var paints := {}
static var skirts := {}
var panels: MeshInstance3D
var last := ""
var last_failures := -1
var model := ""
var surfaces := []

func bind(view, key: String) -> void:
    model = key
    for part in [view.hull,view.gun,view.turret]:
        if part is MeshInstance3D:
            for i in part.mesh.get_surface_count():
                var original = part.get_active_material(i)
                if original is StandardMaterial3D and original not in view.treads and original.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
                    surfaces.append([part,i,original])
    panels = MeshInstance3D.new()
    panels.name = "GuardSkirts"
    panels.visibility_range_end = 105
    panels.visibility_range_end_margin = 10
    panels.visible = false
    view.hull.add_child(panels)
    refresh(view)

func refresh(view) -> void:
    var kit = view.get_parent().kit
    if kit.variant==last and kit.failures==last_failures:
        return
    last = kit.variant
    last_failures = kit.failures
    var tint := Color.from_string(kit.package.paint,Color.WHITE)
    panels.visible = kit.package.kit=="skirts"
    if panels.visible and not panels.mesh:
        if not skirts.has(model):
            skirts[model] = build_panels(model)
        panels.mesh = skirts[model]
    for row in surfaces:
        var worn: bool = kit.immobilized() if row[0]==view.hull else kit.jammed()
        var paint := Color(.46,.43,.39) if worn else tint
        var id := str(row[2].get_instance_id())+paint.to_html()
        if not paints.has(id):
            var mat: StandardMaterial3D = row[2].duplicate()
            mat.albedo_color *= paint
            mat.roughness = maxf(mat.roughness,.85 if worn else .63)
            paints[id] = mat
        row[0].set_surface_override_material(row[1],paints[id])
    for belt in view.treads:
        belt.albedo_color = Color(.38,.33,.27) if kit.immobilized() else Color(.89,.83,.74)

static func build_panels(key: String) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var plate := BoxMesh.new()
    plate.size = Vector3(.112,.55,.828)
    var bolt := CylinderMesh.new()
    bolt.radial_segments = 6
    bolt.top_radius = .023
    bolt.bottom_radius = .028
    bolt.height = .029
    var metal := StandardMaterial3D.new()
    metal.vertex_color_use_as_albedo = true
    metal.metallic = .27
    metal.roughness = .81
    st.set_material(metal)
    var side_x := 1.845 if key=="abrams" else 1.85
    for side in [-1,1]:
        for i in 7:
            var center := Vector3(side*side_x,1.024,-2.35+i*.85)
            var color := Color(.22,.255,.164).lerp(Color(.125,.147,.095),float((i*7)%5)/5.)
            add_piece(st,plate,Transform3D(Basis.IDENTITY,center),color)
            for z in [-.315,.315]:
                for y in [-.19,.19]:
                    add_piece(st,bolt,Transform3D(Basis(Vector3.FORWARD,PI/2),center+Vector3(side*.063,y,z)),Color(.11,.12,.09))
    return st.commit()

static func add_piece(st: SurfaceTool, mesh: PrimitiveMesh, pose: Transform3D, tint: Color) -> void:
    var a := mesh.get_mesh_arrays()
    for index in a[Mesh.ARRAY_INDEX]:
        st.set_color(tint)
        st.set_normal(pose.basis*a[Mesh.ARRAY_NORMAL][index])
        st.add_vertex(pose*a[Mesh.ARRAY_VERTEX][index])
