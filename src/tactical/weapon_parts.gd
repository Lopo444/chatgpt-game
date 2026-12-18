extends RefCounted
## Shared unskinned parts in the private carbine's grip coordinates (+Z forward).
const Finish = preload("res://src/tactical/armor_finish.gd")
static var meshes := {}
const STEEL = Color(.057,.064,.068)
const DARK = Color(.022,.027,.029)
const EDGE = Color(.115,.122,.118)

static func box(st: SurfaceTool, pos: Vector3, size: Vector3, color: Color, angle := 0.) -> void:
    var block := BoxMesh.new()
    block.size = size
    Finish.add_piece(st,block,Transform3D(Basis(Vector3.RIGHT,angle),pos),color)

static func tube(st: SurfaceTool, pos: Vector3, r: float, length: float, color: Color) -> void:
    var cylinder := CylinderMesh.new()
    cylinder.radial_segments = 24
    cylinder.top_radius = r
    cylinder.bottom_radius = r
    cylinder.height = length
    Finish.add_piece(st,cylinder,Transform3D(Basis(Vector3.RIGHT,PI*.5),pos),color)

static func mesh(id: String) -> ArrayMesh:
    if meshes.has(id):
        return meshes[id]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.metallic = .42
    mat.roughness = .59
    st.set_material(mat)
    if id=="service_rifle":
        var body := Vector3(-.084,1.425,.34)
        box(st,body,Vector3(.053,.078,.41),STEEL)
        box(st,body+Vector3(0,-.09,-.02),Vector3(.045,.15,.073),DARK)
        tube(st,body+Vector3.BACK*.28,.012,.26,DARK)
        for z in [.18,.51]:
            box(st,Vector3(-.084,1.477,z),Vector3(.008,.032,.016),EDGE)
    elif id=="optic":
        var center := Vector3(-.085,1.495,.374)
        box(st,center+Vector3.DOWN*.038,Vector3(.035,.037,.103),DARK)
        tube(st,center,.023,.185,STEEL)
        for z in [-.07,.07]:
            tube(st,center+Vector3.BACK*z,.029,.046,DARK)
            tube(st,center+Vector3.BACK*z*1.34,.021,.002,Color(.026,.106,.117))
        for z in [-.032,.032]:
            tube(st,center+Vector3.BACK*z,.026,.012,EDGE)
        box(st,center+Vector3.UP*.025,Vector3(.019,.014,.018),STEEL)
    else:
        var slide := Vector3(-.125,1.392,.302)
        box(st,slide,Vector3(.033,.035,.202),STEEL)
        box(st,slide+Vector3.UP*.018,Vector3(.027,.004,.198),EDGE)
        box(st,slide+Vector3(0,-.023,-.008),Vector3(.034,.019,.177),DARK)
        box(st,slide+Vector3(0,-.079,-.064),Vector3(.034,.118,.051),DARK,.23)
        box(st,slide+Vector3(0,-.136,-.078),Vector3(.037,.012,.058),STEEL,.23)
        box(st,slide+Vector3(0,-.046,.005),Vector3(.012,.038,.007),STEEL)
        box(st,slide+Vector3(0,-.064,-.015),Vector3(.012,.005,.047),STEEL)
        for i in 9:
            box(st,slide+Vector3(0,0,-.088+i*.004),Vector3(.034,.029,.0018),DARK,.15)
        for x in [-.009,.009]:
            box(st,slide+Vector3(x,.023,-.087),Vector3(.008,.009,.013),DARK)
            box(st,slide+Vector3(x,.024,-.094),Vector3(.003,.003,.001),Color(.74,.74,.58))
        box(st,slide+Vector3(0,.023,.087),Vector3(.004,.009,.013),DARK)
        tube(st,slide+Vector3.BACK*.101,.008,.006,EDGE)
        tube(st,slide+Vector3.BACK*.105,.006,.003,Color(.005,.005,.005))
    meshes[id] = st.commit()
    return meshes[id]

static func socket(values: Array) -> Vector3:
    return Vector3(values[0],values[1],values[2])
