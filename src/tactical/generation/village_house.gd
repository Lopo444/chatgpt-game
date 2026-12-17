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

func make(style: int) -> MeshInstance3D:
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
        var glass := Color(.047,.078,.093,.12)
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
                    box(Vector3(0,1.37,4.04),Vector3(1.51,2.46,.14),lintel,yaw)
                    box(Vector3(0,1.33,4.13),Vector3(1.23,2.34,.095),trim,yaw)
                    box(Vector3(0,.13,4.38),Vector3(1.72,.23,.79),base,yaw)
                    box(Vector3(0,2.75,4.41),Vector3(1.94,.13,1.12),roof,yaw,.13)
                    continue
                box(Vector3(x,1.92,4.04),Vector3(1.55,1.68,.13),lintel,yaw)
                box(Vector3(x,1.92,4.12),Vector3(1.33,1.46,.06),glass,yaw)
                box(Vector3(x,1.92,4.18),Vector3(.055,1.46,.04),trim,yaw)
                box(Vector3(x,2.21,4.18),Vector3(1.35,.06,.04),trim,yaw)
                box(Vector3(x,1.07,4.16),Vector3(1.68,.12,.34),base,yaw)
        st.index()
        designs[style] = st.commit()
    home.mesh = designs[style]
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    home.material_override = mat
    preload("res://src/tactical/generation/surface_library.gd").structure(home,"field_house" if style==2 else "cottage")
    if home.material_override is ShaderMaterial:
        home.material_override.set_shader_parameter("mode",4)
    return home
