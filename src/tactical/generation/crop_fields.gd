extends RefCounted
## Visual labels for the existing arable land-use codes. No save or sim state.
enum Crop { WHEAT, CORN, SUNFLOWER }
enum Stage { DORMANT, YOUNG, MATURE, CUT }
const ROW_SPACING := [0.59, 0.91, 1.04]
const PLANT_SPACING := [0.83, 1.18, 1.31]

static func crop_at(use: float) -> int:
    if use <= .27 or use >= .45:
        return -1
    return Crop.WHEAT if use < .325 else (Crop.CORN if use < .385 else Crop.SUNFLOWER)

static func season_month(unix_time: int, latitude: float) -> int:
    var month := 8
    if unix_time > 0:
        month = int(Time.get_datetime_dict_from_unix_time(unix_time).month)
        if latitude < -5.:
            month = (month+5)%12+1
    for arg in OS.get_cmdline_user_args():
        var value := arg.get_slice("=",1)
        if arg.begins_with("--crop-month=") and value.is_valid_int() and int(value) in range(1,13):
            month = int(value)
    return month

static func stage(crop: int, month: int) -> int:
    if crop == Crop.WHEAT:
        if month in [4,5,6]:
            return Stage.YOUNG
        if month in [7,8]:
            return Stage.MATURE
        return Stage.CUT if month in [9,10,11] else Stage.DORMANT
    if month in [5,6]:
        return Stage.YOUNG
    if month in [7,8,9]:
        return Stage.MATURE
    return Stage.CUT if month in [10,11] else Stage.DORMANT

static func tint(crop: int, phase: int) -> Vector3:
    match phase:
        Stage.DORMANT: return Vector3(.89,.82,.66)
        Stage.YOUNG: return Vector3(.72,.96,.63)
        Stage.CUT: return Vector3(1.01,.89,.60)
        _:
            match crop:
                Crop.WHEAT: return Vector3(1.19,1.00,.59)
                Crop.CORN: return Vector3(.76,.90,.64)
                _: return Vector3(.91,.91,.63)

static func build(palette, crop: int, phase: int, detail := true) -> Mesh:
    if phase in [Stage.DORMANT,Stage.CUT]:
        return null
    var mesh := SurfaceTool.new()
    mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    var green := Color("45643a") if crop != Crop.WHEAT else Color("5d7742")
    var seeded := RandomNumberGenerator.new()
    seeded.seed = 3019+crop
    var height: float = [.87,1.91,1.57][crop]
    var count := (4 if detail else 3) if crop == Crop.WHEAT else 1
    if phase == Stage.YOUNG:
        height *= .40
    if crop == Crop.WHEAT and phase == Stage.MATURE:
        green = Color("796432")
    for stalk in count:
        var base := Vector3(seeded.randf_range(-.22,.22),0.,seeded.randf_range(-.19,.19))
        var top := base+Vector3(seeded.randf_range(-.11,.11),height*seeded.randf_range(.85,1.05),seeded.randf_range(-.08,.08))
        stem(mesh,base,top,.006 if crop == Crop.WHEAT else .016,height,green,detail and crop!=Crop.WHEAT)
        var leaves := (2 if detail else 1) if crop == Crop.WHEAT else ((6 if crop == Crop.CORN else 5) if detail else 3)
        for index in leaves:
            var t := .21+float(index)*(.53/maxi(1,leaves-1))
            var root := base.lerp(top,t)
            var angle := index*2.39996+stalk*.9
            var direction := Vector3(cos(angle),0,sin(angle))
            var span: float = [.18,.53,.35][crop] * (.63 if phase == Stage.YOUNG else 1.)
            var blade_width: float = [.019,.065,.091][crop] * (.69 if phase == Stage.YOUNG else 1.)
            blade(mesh,root,direction,span,blade_width,height,green.lightened(index*.018),detail and crop!=Crop.WHEAT,crop==Crop.CORN)
        if phase == Stage.MATURE:
            match crop:
                Crop.WHEAT:
                    if detail:
                        grain_head(mesh,top,height)
                    else:
                        crossed_stem(mesh,top-Vector3.UP*.13,top+Vector3.UP*.03,.017,height,Color("a28a51"))
                Crop.CORN:
                    if detail:
                        tassel(mesh,top,height)
                        var ear := base.lerp(top,.61)+Vector3(.052,0.,0.)
                        stem(mesh,ear,ear+Vector3(.085,.18,0.),.027,height,Color("687847"),true)
                    else:
                        crossed_stem(mesh,top-Vector3.UP*.02,top+Vector3.UP*.08,.009,height,Color("947f52"))
                Crop.SUNFLOWER:
                    flower(mesh,top+Vector3.UP*.04,height,detail)
    var paint := ShaderMaterial.new()
    paint.shader = preload("res://src/tactical/generation/native_ground_cover.gdshader")
    paint.set_shader_parameter("wind_dir",palette.wind)
    paint.set_shader_parameter("fine_leaves",detail and crop!=Crop.WHEAT)
    paint.set_shader_parameter("breeze",0. if palette.preset=="performance" else palette.breeze*1.65)
    palette.weather_parameters(paint)
    mesh.set_material(paint)
    return mesh.commit()

static func crossed_stem(mesh: SurfaceTool, start: Vector3, end: Vector3, width: float, height: float, color: Color) -> void:
    for side in [Vector3.RIGHT,Vector3.BACK]:
        var offset: Vector3 = side*width
        var normal: Vector3 = (Vector3.UP*.63+Vector3(offset.z,0.,-offset.x).normalized()).normalized()
        quad(mesh,start-offset,start+offset,end+offset*.55,end-offset*.55,normal,height,color)

static func blade(mesh: SurfaceTool, root: Vector3, direction: Vector3, span: float, width: float, height: float, color: Color, detail: bool, arch: bool) -> void:
    if detail:
        curved_leaf(mesh,root,direction,span,width,height,color,arch)
        return
    var side := direction.cross(Vector3.UP)
    var middle := root+direction*span*.49+Vector3.UP*span*.26
    var end := root+direction*span+Vector3.UP*span*.12
    var normal := (Vector3.UP+direction*.34).normalized()
    quad(mesh,root-side*width*.12,root+side*width*.12,middle+side*width,middle-side*width,normal,height,color)
    triangle(mesh,middle-side*width,middle+side*width,end,normal,height,color.lightened(.07))

static func stem(mesh: SurfaceTool, start: Vector3, end: Vector3, width: float, height: float, color: Color, round_stem: bool) -> void:
    if not round_stem:
        crossed_stem(mesh,start,end,width,height,color)
        return
    for i in 5:
        var a := float(i)*TAU/5.
        var b := a+TAU/5.
        var left := Vector3(cos(a),0.,sin(a))*width
        var right := Vector3(cos(b),0.,sin(b))*width
        quad(mesh,start+left,start+right,end+right*.46,end+left*.46,(left+right+Vector3.UP*.02).normalized(),height,color)

static func curved_leaf(mesh: SurfaceTool, root: Vector3, direction: Vector3, span: float, width: float, height: float, color: Color, arch: bool) -> void:
    var ridge := root
    var edge_left := root
    var edge_right := root
    var rise := .54 if arch else .32
    for i in range(1,6):
        var t := float(i)*.20
        var side := direction.cross(Vector3.UP).rotated(direction,t*.37)
        var center := root+direction*span*t+Vector3.UP*span*(rise*sin(t*PI*.92)-.25*t*t)
        var profile := sin(PI*t) if arch else pow(sin(PI*t),.66)
        var w := width*profile
        var left := center-side*w-Vector3.UP*w*.22
        var right := center+side*w-Vector3.UP*w*.22
        var mid := center+Vector3.UP*w*.12
        var shade := color.lightened(.035+float(i)*.009)
        var deep := color.darkened(.18)
        var normal := (Vector3.UP+direction*(t-.26)*.43).normalized()
        if i<5:
            leaf_section(mesh,edge_left,ridge,mid,left,normal,height,deep,shade,Vector4(-1.,0.,t-.20,t))
            leaf_section(mesh,ridge,edge_right,right,mid,normal,height,shade,deep,Vector4(0.,1.,t-.20,t))
        else:
            vertex(mesh,edge_left,normal,height,deep,Vector2(-1.,t-.20))
            vertex(mesh,ridge,normal,height,shade,Vector2(0.,t-.20))
            vertex(mesh,center,normal,height,shade,Vector2(0.,1.))
            vertex(mesh,ridge,normal,height,shade,Vector2(0.,t-.20))
            vertex(mesh,edge_right,normal,height,deep,Vector2(1.,t-.20))
            vertex(mesh,center,normal,height,shade,Vector2(0.,1.))
        ridge = mid
        edge_left = left
        edge_right = right

static func leaf_section(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, height: float, low: Color, high: Color, uv := Vector4(0.,0.,-1.,-1.)) -> void:
    var start_outer := Vector2(uv.x,uv.z)
    var start_inner := Vector2(uv.y,uv.z)
    var end_inner := Vector2(uv.y,uv.w)
    var end_outer := Vector2(uv.x,uv.w)
    vertex(mesh,a,normal,height,low,start_outer)
    vertex(mesh,b,normal,height,high,start_inner)
    vertex(mesh,c,normal,height,high,end_inner)
    vertex(mesh,a,normal,height,low,start_outer)
    vertex(mesh,c,normal,height,high,end_inner)
    vertex(mesh,d,normal,height,low,end_outer)

static func tassel(mesh: SurfaceTool, top: Vector3, height: float) -> void:
    var color := Color("9b8152")
    crossed_stem(mesh,top-Vector3.UP*.045,top+Vector3.UP*.18,.008,height,color)
    for index in 5:
        var angle := index*2.39996
        var side := Vector3(cos(angle),0.,sin(angle))
        var base := top+Vector3.UP*(.012*index-.036)
        var tip := base+side*(.10+.015*(index%2))+Vector3.UP*(.105-.007*index)
        crossed_stem(mesh,base,tip,.009,height,color.lightened(.035*index))

static func grain_head(mesh: SurfaceTool, top: Vector3, height: float) -> void:
    for side in [Vector3.RIGHT,Vector3.BACK]:
        var normal: Vector3 = side.cross(Vector3.UP)
        for index in 5:
            var base: Vector3 = top-Vector3.UP*(.148-index*.033)
            var width: Vector3 = side*(.018-float(index)*.0015)
            var gold := Color("a18b54").lightened(.04*index)
            for sign_value in [-1.,1.]:
                var v: Vector3 = width*sign_value
                var origin := base + v*.18
                var shoulder := base + v*.92 + Vector3.UP*.018
                var tip := base + v*.85 + Vector3.UP*.044
                triangle(mesh,origin,shoulder,tip,normal,height,gold)
                triangle(mesh,origin,tip,base+Vector3.UP*.038,normal,height,gold.darkened(.16))
                triangle(mesh,shoulder,tip,base+v*1.20+Vector3.UP*.077,normal,height,gold.lightened(.12))

static func flower(mesh: SurfaceTool, center: Vector3, height: float, detail: bool) -> void:
    var right := Vector3(.79,0.,-.61)
    var up := Vector3(.18,.95,.24).normalized()
    var front := right.cross(up).normalized()
    var petals := 15 if detail else 7
    for index in petals:
        var a := float(index)*TAU/petals
        var b := a+TAU/petals
        var mid := (a+b)*.5
        var edge_a := right*cos(a)+up*sin(a)
        var edge_b := right*cos(b)+up*sin(b)
        var direction := right*cos(mid)+up*sin(mid)
        var tangent := -right*sin(mid)+up*cos(mid)
        var hub := center+front*.014
        var petal := Color("b7832b") if index%2==0 else Color("ac7624")
        var wing := .023
        var tip := center+direction*(.134+.012*sin(index*2.4))
        var shoulder := center+direction*.109
        if detail:
            var base_a := center+edge_a*.059
            var base_b := center+edge_b*.059
            var crown := shoulder+front*.019
            leaf_section(mesh,base_a,base_b,crown+tangent*wing,crown-tangent*wing,front,height,petal.darkened(.21),petal)
            quad(mesh,crown-tangent*wing,crown+tangent*wing,tip+tangent*.008,tip-tangent*.008,front,height,petal.lightened(.09))
            quad(mesh,hub+edge_a*.04,hub+edge_b*.04,center+edge_b*.073,center+edge_a*.073,front,height,Color("5d432a").lightened(index%3*.025))
            triangle(mesh,hub+front*.006,hub+edge_a*.044,hub+edge_b*.044,front,height,Color("3f2e24").lightened(index%3*.045))
        else:
            triangle(mesh,center+edge_a*.045,center+edge_b*.045,tip,front,height,petal)
            triangle(mesh,hub,hub+edge_a*.074,hub+edge_b*.074,front,height,Color("563c27"))

static func quad(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, height: float, color: Color) -> void:
    triangle(mesh,a,b,c,normal,height,color)
    triangle(mesh,a,c,d,normal,height,color)

static func triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, height: float, color: Color) -> void:
    vertex(mesh,a,normal,height,color)
    vertex(mesh,b,normal,height,color)
    vertex(mesh,c,normal,height,color)

static func vertex(mesh: SurfaceTool, p: Vector3, normal: Vector3, height: float, color: Color, leaf := Vector2(0.,-1.)) -> void:
    mesh.set_normal(normal)
    mesh.set_color(color)
    mesh.set_uv(Vector2(0.,clampf(p.y/height,0.,1.)))
    mesh.set_uv2(leaf)
    mesh.add_vertex(p)
