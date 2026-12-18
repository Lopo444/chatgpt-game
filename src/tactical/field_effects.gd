extends Node3D
## Local presentation. No simulation RNG, damage or save ownership.
const Surfaces = preload("res://src/tactical/generation/surface_library.gd")
const SETTINGS := "user://field_presentation.cfg"
const LIMIT := 96
const MARK_LIMIT := 24
var blood := 1
var live: Array[Dictionary] = []
var pool: Array[MeshInstance3D] = []
var random := RandomNumberGenerator.new()
var mark: Texture2D
var plane := PlaneMesh.new()
var sphere := SphereMesh.new()
var chip := BoxMesh.new()
var plume := QuadMesh.new()
var puff: Texture2D

func _ready() -> void:
    random.randomize()
    mark = Surfaces.texture("blood.png")
    var settings := ConfigFile.new()
    if settings.load(SETTINGS) == OK:
        blood = clampi(int(settings.get_value("effects","blood",1)),0,2)
    plane.size = Vector2.ONE
    sphere.radial_segments = 6
    sphere.rings = 3
    var gradient := Gradient.new()
    gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.45),Color(1,1,1,0)])
    gradient.offsets = PackedFloat32Array([0.0,0.46,1.0])
    var tex := GradientTexture2D.new()
    tex.gradient = gradient
    tex.fill = GradientTexture2D.FILL_RADIAL
    tex.fill_from = Vector2(0.5,0.5)
    tex.fill_to = Vector2(1,0.5)
    tex.width = 64
    tex.height = 64
    puff = tex

func set_blood(level: int, persist := true) -> void:
    blood = clampi(level,0,2)
    for i in range(live.size()-1,-1,-1):
        if live[i].red:
            recycle(i)
    if persist:
        var settings := ConfigFile.new()
        settings.set_value("effects","blood",blood)
        if settings.save(SETTINGS) != OK:
            push_warning("Blood preference could not be saved")

func recycle(index: int) -> void:
    var item: Dictionary = live[index]
    item.node.hide()
    pool.append(item.node)
    live.remove_at(index)

func emit_piece(mesh: Mesh, at: Vector3, color: Color, size: float, velocity: Vector3, seconds: float, red := false) -> void:
    if live.size() >= LIMIT:
        recycle(0)
    var node: MeshInstance3D
    if pool.is_empty():
        node = MeshInstance3D.new()
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        node.material_override = StandardMaterial3D.new()
        add_child(node)
    else:
        node = pool.pop_back()
    var mat := node.material_override as StandardMaterial3D
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if mesh == plume else BaseMaterial3D.BILLBOARD_DISABLED
    mat.billboard_keep_scale = true
    mat.albedo_texture = mark if mesh == plane else (puff if mesh == plume else null)
    mat.albedo_color = color
    node.mesh = mesh
    node.global_position = at
    node.rotation = Vector3(0,random.randf_range(0,TAU),0)
    node.scale = Vector3.ONE*size
    node.visibility_range_end = 115 if red else 230
    node.show()
    live.append({"node":node,"velocity":velocity,"life":seconds,"left":seconds,"red":red,"opacity":color.a,"size":size})

func nearby(point: Vector3, radius: float) -> bool:
    var camera := get_viewport().get_camera_3d()
    return not camera or camera.global_position.distance_squared_to(point)<radius*radius

func discharge(at: Vector3, direction: Vector3, cannon: bool) -> void:
    if live.size()>LIMIT-12 or not nearby(at,130 if cannon else 28):
        return
    if cannon:
        emit_piece(plume,at+direction*.54,Color(1.,.64,.23,.94),1.95,direction*4.,.078)
        emit_piece(plume,at+direction*.36,Color(1.,.95,.72,.98),.89,direction*3.,.055)
        for i in 4:
            var axis := direction.rotated(Vector3.UP,(float(i)-1.5)*.37)
            emit_piece(plume,at+axis*.57,Color(.68,.61,.48,.32),1.1,axis*2.4+Vector3.UP*.35,.58)
    else:
        emit_piece(plume,at+direction*.08,Color(.75,.72,.68,.24),.18,direction*.6+Vector3.UP*.24,.17)

func impact(at: Vector3, infantry: bool, fatal: bool, seated: bool) -> void:
    if not nearby(at,180):
        return
    if infantry:
        if blood==0 or not nearby(at,115):
            return
        var wound := at if seated else at+Vector3.UP*1.23
        emit_piece(plume,wound,Color(0.43,0.055,0.038,0.62),0.17*blood,Vector3.UP*0.16,0.22,true)
        if mark and not seated and (fatal or blood==2):
            var count := 0
            for item in live:
                if item.node.mesh==plane:
                    count+=1
            if count>=MARK_LIMIT:
                for i in live.size():
                    if live[i].node.mesh==plane:
                        recycle(i)
                        break
            var ground := at + Vector3(random.randf_range(-0.18,0.18),0,random.randf_range(-0.18,0.18))
            if get_parent().has_method("terrain_height_at"):
                ground.y = get_parent().terrain_height_at(ground)
            emit_piece(plane,ground+Vector3.UP*0.035,Color(0.85,0.65,0.62,random.randf_range(.68,.92)),random.randf_range(.48,.72)*(.8 if blood==1 else 1.2),Vector3.ZERO,7.0*blood,true)
    else:
        burst(at+Vector3.UP*1.25, fatal)

func burst(point: Vector3, large: bool) -> void:
    if not nearby(point,230):
        return
    var scale_factor := 3.0 if large else 0.55
    emit_piece(plume,point,Color(1,.59,.17,.98),scale_factor,Vector3.UP,0.18)
    if large:
        for i in 8:
            var angle := i*TAU/8.
            var outward := Vector3(cos(angle),.12,sin(angle))
            emit_piece(plume,point+outward*.6,Color(.54,.45,.35,.36),1.3,outward*3.,.82)
        for i in 3:
            var wind := Vector3(.61,.86+.25*i,-.22)
            emit_piece(plume,point+Vector3.UP*i*.51,Color(.15,.14,.13,.46),2.2+.55*i,wind,5.2+i)
    for i in (9 if large else 3):
        var dir := Vector3(random.randf_range(-1,1),random.randf_range(.4,1.4),random.randf_range(-1,1))
        emit_piece(chip,point,Color(.36,.31,.24),.05*scale_factor,dir*3.1,0.68)
        emit_piece(plume,point+dir*(scale_factor*.3),Color(.23,.21,.19,.62),scale_factor*.72,dir*.9,2.6 if large else .52)

func shell_hit(at: Vector3, surface: String, back: Vector3, fatal: bool) -> void:
    if not nearby(at,230):
        return
    var metal := surface in ["armor","metal"]
    var soil := surface=="soil"
    var dust := Color(.62,.49,.32,.65) if soil else Color(.55,.54,.51,.58)
    if surface=="vegetation":
        dust = Color(.36,.35,.19,.58)
    if metal:
        dust = Color(.21,.22,.24,.62)
    if fatal and surface=="armor":
        burst(at,true)
    var count := 7 if live.size()<LIMIT-24 else 3
    for i in count:
        var angle := TAU*(i+random.randf_range(-.2,.2))/count
        var radial := Vector3(cos(angle),random.randf_range(.25,1.),sin(angle))
        var eject := radial+back*(.15 if soil else .84)
        var spark := metal or i==0
        var color := Color(1.,.68,.21) if spark else dust.darkened(.33)
        emit_piece(chip,at,color,.056 if spark else .09,eject*random.randf_range(3.5,7.),.31 if spark else .64)
        if spark:
            emit_piece(plume,at,Color(1.,.68,.25,.94),.14,eject*6.,.24)
        if soil or i%2==0:
            emit_piece(plume,at+eject*.18,dust,1.24 if soil else .81,eject*(1.8 if soil else 1.25),1.28 if soil else .82)
    emit_piece(plume,at+back*.22,Color(.18,.17,.16,.58),1.12,Vector3(.23,1.36,.12),1.9)
    emit_piece(plume,at+back*.19,Color(1.,.39,.07,.95),2.12,Vector3.UP*3.9,.155)
    emit_piece(plume,at+back*.38,Color(1.,.91,.63,1.),1.13,Vector3.UP*4.,.092)

func surface_hit(point: Vector3, back: Vector3) -> void:
    if nearby(point,120) and live.size()<LIMIT-24:
        emit_piece(plume,point,Color(.66,.62,.54,.43),.35,back*.4+Vector3.UP*.43,.31)
        emit_piece(chip,point,Color(.41,.38,.31),.036,back*1.6+Vector3.UP,.23)

func dust(point: Vector3) -> void:
    if nearby(point,100) and live.size()<LIMIT-24:
        emit_piece(plume,point,Color(.68,.56,.39,.31),.88,Vector3.UP*.42,.85)

func advance(dt: float) -> void:
    for i in range(live.size()-1,-1,-1):
        var item: Dictionary = live[i]
        item.left -= dt
        if item.left<=0:
            recycle(i)
            continue
        var node: MeshInstance3D = item.node
        var progress: float = 1.0-item.left/item.life
        if node.mesh==chip:
            item.velocity.y -= dt*9.8
            node.rotate_x(dt*4)
        if node.mesh==plume:
            node.scale = Vector3.ONE*item.size*(1+progress*1.7)
        node.position += item.velocity*dt
        node.material_override.albedo_color.a = item.opacity*minf(1.0,(1-progress)*3)
