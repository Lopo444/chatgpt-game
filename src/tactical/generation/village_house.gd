extends RefCounted
## Shared 8 m reference shell. Encode wall, tile and trim groups in vertex alpha.
static var designs := {}
var st := SurfaceTool.new()
var block := BoxMesh.new()
var buffers: Array

func box(center: Vector3, size: Vector3, color: Color, turn := 0.0, tilt := 0.0) -> void:
    var basis := Basis(Vector3.UP,turn)
    var frame := basis*Basis(Vector3.RIGHT,tilt)
    for i in buffers[Mesh.ARRAY_INDEX]:
        st.set_color(color)
        st.set_normal(frame*buffers[Mesh.ARRAY_NORMAL][i])
        st.add_vertex(basis*center+frame*(buffers[Mesh.ARRAY_VERTEX][i]*size))

func make(style: int, legacy_finish := true) -> MeshInstance3D:
    var home := MeshInstance3D.new()
    home.name = "Masonry"
    if not designs.has(style):
        buffers = block.get_mesh_arrays()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var wall: Color = [Color(.77,.65,.44),Color(.69,.73,.69),Color(.53,.37,.24),Color(.65,.55,.38)][style]
        var roof: Color = [Color(.55,.18,.085,.5),Color(.21,.23,.26,.5),Color(.36,.20,.12,.5),Color(.33,.16,.09,.5)][style]
        var base := Color(.24,.23,.21,.12)
        var lintel := Color(.55,.51,.41,.12)
        var trim := Color(.115,.079,.052,.12)
        var glass := Color(.16,.24,.26,.21)
        box(Vector3(0,-.1,0),Vector3(8.05,.94,8.05),base)
        box(Vector3(0,1.96,0),Vector3(8,3.4,8),wall)
        for side in [-1,1]:
            box(Vector3(0,4.72,side*2.12),Vector3(8.68,.2,4.97),roof,0,side*.51)
            box(Vector3(0,3.51,side*4.23),Vector3(8.68,.18,.17),trim)
            for v in [Vector3(4*side,3.62,-4),Vector3(4*side,5.91,0),Vector3(4*side,3.62,4)]:
                st.set_color(wall)
                st.set_normal(Vector3.RIGHT*side)
                st.add_vertex(v)
        box(Vector3(0,5.94,0),Vector3(8.76,.18,.26),roof)
        box(Vector3(1.75,5.35,-1.2),Vector3(.58,2.4,.65),base)
        box(Vector3(1.75,6.61,-1.2),Vector3(.72,.14,.78),trim)
        for face in 4:
            var yaw := face*PI*.5
            for x in [-2.43,0.,2.43]:
                if x==0 and face%2==0:
                    entrance(yaw,trim,lintel,roof)
                    continue
                if style%2==0:
                    for side in [-1,1]:
                        box(Vector3(x+side*.99,1.93,4.1),Vector3(.36,1.72,.095),Color(.21,.33,.29,.12),yaw)
                box(Vector3(x,1.92,4.04),Vector3(1.55,1.68,.13),lintel,yaw)
                box(Vector3(x,1.92,4.12),Vector3(1.33,1.46,.06),glass,yaw)
                box(Vector3(x,1.92,4.18),Vector3(.055,1.46,.04),trim,yaw)
                box(Vector3(x,2.21,4.18),Vector3(1.35,.06,.04),trim,yaw)
                box(Vector3(x,1.07,4.16),Vector3(1.68,.12,.34),base,yaw)
        st.index()
        designs[style] = st.commit()
    home.mesh = designs[style]
    if not legacy_finish:
        return home
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    home.material_override = mat
    preload("res://src/tactical/generation/surface_library.gd").structure(home,"field_house" if style==2 else "cottage")
    if home.material_override is ShaderMaterial:
        home.material_override.set_shader_parameter("mode",4)
    return home

# All shells fit the same eight-metre reference footprint. Alpha selects
# trim, glass, roof or wall in the existing fracture-aware material.
func block_shell(kind: String, style: int) -> MeshInstance3D:
    var home := MeshInstance3D.new()
    home.name = "Masonry"
    var key := kind+str(style)
    if not designs.has(key):
        buffers = block.get_mesh_arrays()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var wall: Color = [Color(.77,.68,.54),Color(.58,.56,.49),Color(.74,.63,.53),Color(.62,.66,.6)][style]
        var trim: Color = [Color(.23,.26,.25,.13),Color(.34,.23,.15,.13),Color(.15,.24,.31,.13),Color(.18,.29,.24,.13)][style]
        var sill := Color(.66,.64,.57,.13)
        var glass := Color(.19,.29,.33,.21)
        var roof := Color(.35,.38,.4,.5)
        var yard := kind!="apartments"
        var barn := kind=="barn"
        var eaves := 4.5 if barn else 6.
        box(Vector3(0,eaves*.5,0),Vector3(8,eaves,8),wall)
        box(Vector3(0,-.06,0),Vector3(8.08,.91,8.08),sill)
        if barn:
            gable(eaves,1.55+.16*style,wall,Color(.6,.39,.26,.5) if style<2 else Color(.26,.29,.31,.5))
        else:
            box(Vector3(0,6.03,0),Vector3(8.36,.23,8.32),roof)
            for face in 4:
                box(Vector3(0,6.23,3.98),Vector3(8.14,.32,.17),sill,face*PI*.5)
            for x in [-2,1]:
                box(Vector3(x,6.43,-1),Vector3(1.41,.61,1.68),trim)
                box(Vector3(x,6.78,-1),Vector3(1.5,.12,1.8),sill)
        for face in 4:
            var yaw := face*PI*.5
            for x in [-3.89,3.89]:
                box(Vector3(x,eaves*.5,4.03),Vector3(.17,eaves,.15),trim,yaw)
            if yard and face%2==0:
                box(Vector3(0,2,4.06),Vector3(4.1,4,.14),trim,yaw)
                for row in 15:
                    box(Vector3(0,.15+row*.25,4.15),Vector3(3.82,.225,.065),Color(.41,.44,.42,.1),yaw)
                box(Vector3(0,4.1,4.38),Vector3(4.48,.11,.86),trim,yaw)
                for side in [-1,1]:
                    box(Vector3(side*2.48,.56,4.21),Vector3(.13,1.12,.13),Color(.88,.56,.13,.12),yaw)
                continue
            for level in (1 if yard else 2):
                var y := (eaves-.99 if yard else 1.78+level*2.8)
                for col in [-1,0,1]:
                    var x: float = col*2.43
                    if level==0 and col==0 and face%2==0:
                        entrance(yaw,trim,sill,roof)
                        continue
                    var h := 1.17 if yard else 1.63
                    box(Vector3(x,y,4.05),Vector3(2.05,h,.1),sill,yaw)
                    box(Vector3(x,y,4.12),Vector3(1.85,h-.13,.06),glass,yaw)
                    for pane in [-.5,.5]:
                        box(Vector3(x+pane,y,4.16),Vector3(.052,h,.04),trim,yaw)
                    box(Vector3(x,y+.14,4.16),Vector3(1.93,.05,.04),trim,yaw)
                    if level==1 and col==style%3-1:
                        box(Vector3(x,y-.92,4.38),Vector3(2.19,.14,.88),sill,yaw)
                        for j in 9:
                            box(Vector3(x-1.+j*.25,y-.5,4.78),Vector3(.035,.84,.035),trim,yaw)
                        box(Vector3(x,y-.08,4.78),Vector3(2.11,.065,.065),trim,yaw)
        st.index()
        designs[key] = st.commit()
    home.mesh = designs[key]
    return home

func gable(eave: float, rise: float, wall: Color, roof: Color) -> void:
    for side in [-1,1]:
        box(Vector3(0,eave+rise*.5,side*2.08),Vector3(8.55,.16,4.5*sqrt(1.+rise*rise/16.)),roof,0,side*atan(rise/4.))
        for v in [Vector3(4*side,eave,-4),Vector3(4*side,eave+rise,0),Vector3(4*side,eave,4)]:
            st.set_color(wall)
            st.set_normal(Vector3.RIGHT*side)
            st.add_vertex(v)

func entrance(yaw: float, trim: Color, lintel: Color, roof: Color) -> void:
    box(Vector3(0,1.37,4.04),Vector3(1.51,2.46,.14),lintel,yaw)
    box(Vector3(0,1.33,4.13),Vector3(1.23,2.34,.095),trim,yaw)
    box(Vector3(0,1.88,4.191),Vector3(.89,.83,.03),Color(.21,.29,.34,.21),yaw)
    box(Vector3(.4,1.14,4.22),Vector3(.19,.05,.09),lintel,yaw)
    for step in 3:
        box(Vector3(0,step*.105,4.67-step*.25),Vector3(1.74,.15,.32),lintel,yaw)
    box(Vector3(0,2.75,4.41),Vector3(1.94,.13,1.12),roof,yaw,.13)

func regional(kind: String, style: int, palette) -> MeshInstance3D:
    var cottage := kind in ["farm","brick"]
    var shell := make(style,false) if cottage else block_shell(kind,style)
    var paint := ShaderMaterial.new()
    paint.shader = preload("res://src/tactical/generation/masonry.gdshader")
    palette.bind(paint,palette.catalog.shells[kind])
    paint.set_shader_parameter("mode",4)
    if kind in ["brick","apartments"]:
        paint.set_shader_parameter("wall_scale",1.92)
    shell.material_override = paint
    return shell
