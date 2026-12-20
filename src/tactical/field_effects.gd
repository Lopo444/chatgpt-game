extends Node3D
## Local presentation. No simulation RNG, damage or save ownership.
const Surfaces = preload("res://src/tactical/generation/surface_library.gd")
const SETTINGS := "user://field_presentation.cfg"
const LIMIT := 96
const MARK_LIMIT := 24
# Leave room for unit/large-event cues. Repeated small surface contacts do
# not recycle the pool's longer-lived effects under load.
const SURFACE_LIMIT := 72
const SURFACE_FINE_LIMIT := 54
const SURFACE_TINTS := {"soil":Color("ab916f"),"mud":Color("736051"),"sand":Color("cfb88f"),
    "snow":Color("d4dce0"),"wood":Color("aa815a"),"vegetation":Color("789067"),
    "metal":Color("a7a9ab"),"armor":Color("888e96"),"asphalt":Color("7c8081")}
var blood := 1
var live: Array[Dictionary] = []
var pool: Array[MeshInstance3D] = []
var random := RandomNumberGenerator.new()
var mark: Texture2D
var plane := PlaneMesh.new()
var sphere := SphereMesh.new()
const Fracture = preload("res://src/tactical/structure_damage.gd")
var chip := Fracture.fragment()
var flake := Fracture.fragment(true)
var splinter := Fracture.fragment(false,true)
var plume := QuadMesh.new()
var puff: Texture2D
var ground_trail := QuadMesh.new()
static var trail_texture: Texture2D
var active_trails := 0
var stock_wakes := false
const TRAIL_SHARING_LIMIT := 58
const TRAIL_PROFILES := {
    "dry": [Color(.65,.53,.38,.28),.91,.92,.21],
    "sand": [Color(.76,.64,.45,.22),1.05,1.02,.21],
    "damp": [Color(.44,.39,.31,.18),.60,.48,.13],
    "snow": [Color(.80,.85,.87,.32),.82,.66,.19],
    "grit": [Color(.62,.59,.53,.16),.58,.47,.14],
    "wet_road": [Color(.63,.67,.67,.20),.58,.42,.13],
}
static var flame: Texture2D
var brass := CylinderMesh.new()
var scar := QuadMesh.new()
var lamp: OmniLight3D
var light_left := 0.
var mixer: Node3D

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
    stock_wakes = "--stock-ground-wakes" in OS.get_cmdline_user_args()
    brass.radial_segments = 14
    brass.top_radius = .415
    brass.rings = 1
    brass.height = 1.
    if DisplayServer.get_name()!="headless":
        if not flame:
            # Break up the short luminous core with radial jets. Cache one
            # alpha mask for the battlefield, independent of simulation RNG.
            var image := Image.create(96,96,false,Image.FORMAT_RGBA8)
            for y in 96:
                for x in 96:
                    var p := (Vector2(x,y)-Vector2(47.5,47.5))/48.
                    var theta := p.angle()
                    var rim := .42+.33*pow(absf(sin(2.5*theta+.4)),8.)+.07*sin(theta*19.)+.04*cos(theta*29.)
                    var t := p.length()/rim
                    image.set_pixel(x,y,Color(1.,1.-.55*smoothstep(.12,.93,t),1.-.93*smoothstep(.08,.77,t),1.-smoothstep(.14,1.04,t)))
            flame = ImageTexture.create_from_image(image)
        mixer = preload("res://src/tactical/field_sound.gd").new()
        add_child(mixer)
        lamp = OmniLight3D.new()
        lamp.light_color = Color(1.,.63,.26)
        lamp.light_energy = 0.
        lamp.omni_range = 2.6
        add_child(lamp)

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
    if item.node.mesh == ground_trail:
        active_trails -= 1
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
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if mesh==brass else BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.metallic = .74 if mesh==brass else 0.
    mat.roughness = .32 if mesh==brass else 1.
    if mesh==brass:
        mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
    mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if mesh == plume or mesh == ground_trail else BaseMaterial3D.BILLBOARD_DISABLED
    mat.billboard_keep_scale = true
    mat.albedo_texture = mark if mesh == plane else (trail_texture if mesh==ground_trail else (puff if mesh in [plume,scar] else null))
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

func sound(key: String, at: Vector3) -> void:
    if mixer:
        mixer.play_at(key,at)

func firearm(at: Vector3, direction: Vector3, port: Vector3, key: String, quiet: bool, indoor: bool) -> void:
    sound("muted" if quiet else ("indoor" if indoor else key),at)
    if not nearby(at,45):
        return
    var right := direction.cross(Vector3.UP).normalized()
    if nearby(at,16.):
        var eject := right*random.randf_range(1.2,2.1)+Vector3.UP*1.35-direction*.14
        emit_piece(brass,port,Color("d9a65b"),.011,eject,.52)
        live.back().node.scale.y *= 2.1 if key=="sidearm" else 3.8
        if not quiet:
            lamp.global_position = at+direction*.17
            lamp.light_energy = 2.4
            light_left = .046
    var length := .054 if quiet else (.18 if key=="sidearm" else .29)
    for i in (5 if nearby(at,18.) else 1):
        var axis := direction if i==0 else (direction+right.rotated(direction,TAU*i/5.)*.72).normalized()
        var radius := length*(1.45 if i==0 else .28)*random.randf_range(.86,1.08)
        emit_piece(plume,at+axis*(length*.36),Color(1.,.87,.63,.96),radius,axis*1.9,.043)
        live.back().node.material_override.albedo_texture = flame
    emit_piece(plume,at+direction*(length*.36),Color(1.,.98,.76,.99),length*.38,direction*1.4,.037)
    discharge(at,direction,false)

func bullet_hit(at: Vector3, surface: String, back: Vector3) -> void:
    if not nearby(at,92):
        return
    var key := "metal" if surface=="armor" else ("concrete" if surface=="pavement" else surface)
    if key=="vegetation":
        key = "wood"
    sound(key,at)
    var allowance := SURFACE_LIMIT-live.size()
    if allowance<=0:
        return
    var metal := key=="metal"
    var soft_ground := surface in ["soil","mud","sand","snow"]
    var ground := soft_ground or surface in ["pavement","asphalt"]
    var timber := surface in ["wood","vegetation"]
    var tint: Color = SURFACE_TINTS.get(surface,Color("c2beb5"))
    var fine := live.size()<SURFACE_FINE_LIMIT and nearby(at,34.)
    var normal := Vector3.UP if ground else back
    if fine and surface not in ["vegetation","armor","snow"] and not normal.is_zero_approx() and allowance>=4:
        var stamp_size := .085 if soft_ground else .11
        emit_piece(scar,at+normal*.018,Color(.14,.12,.10,.49 if soft_ground else .7),stamp_size,Vector3.ZERO,2. if soft_ground else 3.5)
        var mark_node: MeshInstance3D = live.back().node
        mark_node.basis = Basis.looking_at(normal,Vector3.RIGHT if absf(normal.y)>.95 else Vector3.UP)*Basis(Vector3.UP,PI)
        mark_node.scale = Vector3.ONE*stamp_size
        allowance -= 1
    var puffs := mini(allowance,2 if fine and soft_ground else 1)
    for i in puffs:
        var drift := normal*.34+Vector3.UP*(.24+i*.18)+Vector3.RIGHT*random.randf_range(-.36,.36)
        var opacity := .22 if metal else (.48 if soft_ground else .36)
        var width := .21 if metal else (.45 if soft_ground else .29)
        var lifetime := .22 if metal else (.64 if soft_ground else .40)
        if surface=="mud":
            width *= .7
            lifetime *= .75
        emit_piece(plume,at+normal*.045,Color(tint,opacity),width,drift,lifetime)
    allowance -= puffs
    var count := mini(allowance,(6 if metal else 4) if fine else 1)
    var fragment := splinter if timber else (flake if not metal and not soft_ground else chip)
    for i in count:
        var v := (normal+Vector3(random.randf_range(-1.,1.),random.randf_range(.2,1.4),random.randf_range(-1.,1.)))*(3.4 if metal else 1.1)
        emit_piece(fragment,at+normal*.04,Color(1.,.79,.42) if metal else tint.darkened(.20),.012 if metal else (.027 if timber else .023),v,.16 if metal else .33)
        var bit: MeshInstance3D = live.back().node
        bit.look_at(bit.global_position+v,Vector3.RIGHT if absf(v.normalized().y)>.95 else Vector3.UP)
        bit.scale.z *= 10. if metal else (2.8 if timber else 1.4)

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
    var soil := surface in ["soil","mud","sand"]
    var dust := Color(.62,.49,.32,.65) if soil else Color(.55,.54,.51,.58)
    dust = {"mud":Color(.34,.26,.18,.63),"sand":Color(.83,.69,.46,.57),"asphalt":Color(.24,.24,.25,.66),"brick":Color(.65,.36,.22,.59),"wood":Color(.48,.34,.19,.53)}.get(surface,dust)
    if surface=="vegetation":
        dust = Color(.36,.35,.19,.58)
    if metal:
        dust = Color(.21,.22,.24,.62)
    if fatal and surface=="armor":
        burst(at,true)
    var shard := flake if surface in ["asphalt","pavement"] else chip
    if surface in ["vegetation","wood"]:
        shard = splinter
    var count := 7 if live.size()<LIMIT-24 else 3
    for i in count:
        var angle := TAU*(i+random.randf_range(-.2,.2))/count
        var radial := Vector3(cos(angle),random.randf_range(.25,1.),sin(angle))
        var eject := radial+back*(.15 if soil else .84)
        var spark := metal or i==0
        var color := Color(1.,.68,.21) if spark else dust.darkened(.33)
        emit_piece(shard,at,color,.056 if spark else .19,eject*random.randf_range(3.5,7.),.31 if spark else .64)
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

# Authored opacity mask only. A stitched bed of soft uneven lobes, deliberately
# not a hard disc or sunlit white edge; no samples outside the quad and no imports.
static func make_trail_texture() -> Texture2D:
    const N := 48
    var image := Image.create(N,N,false,Image.FORMAT_RGBA8)
    for y in N:
        for x in N:
            var q := (Vector2(x,y)-Vector2(23.5,23.5))/23.5
            var body := 1.-smoothstep(.18,.93,(q*Vector2(1.0,1.04)).length())
            var pocket := .65+.17*cos(q.x*7.1+q.y*4.)+.12*sin(q.x*12.7-q.y*7.)
            var wisps := .72+.28*smoothstep(-.7,.8,sin(q.x*10.4+q.y*9.2)*cos(q.y*13.))
            image.set_pixel(x,y,Color(1.,1.,1.,clampf(body*pocket*wisps,0.,1.)))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

func dust(point: Vector3, travel := Vector3.ZERO) -> void:
    if stock_wakes:
        if nearby(point,100.) and live.size()<LIMIT-24:
            emit_piece(plume,point,Color(.68,.56,.39,.31),.88,Vector3.UP*.42,.85)
        return
    var field = get_parent()
    if not field or not field.get("battlefield_generator") or not field.get("terrain_services"):
        return
    var landscape = field.battlefield_generator.landscape
    var detail: String = landscape.preset
    var radius := 46. if detail=="performance" else (102. if detail=="high" else 80.)
    var cap := 6 if detail=="performance" else (18 if detail=="high" else 12)
    if live.size()>=TRAIL_SHARING_LIMIT or active_trails>=cap or not nearby(point,radius):
        return
    var terrain = field.terrain_services
    var surface: int = terrain.rain_surface(point)
    if surface==TacticalTerrainServices.RainSurface.WATER:
        return
    var grade: float = terrain.surface_height(point)
    # A deck or other raised prop is not interchangeable with underlying terrain.
    if absf(point.y-grade)>1.2:
        return
    var weather := "dry"
    if surface==TacticalTerrainServices.RainSurface.HARD:
        weather = "wet_road" if landscape.wet>.3 else "grit"
    elif landscape.snow>.3:
        weather = "snow"
    elif landscape.wet>.3:
        weather = "damp"
    elif landscape.climate=="desert":
        weather = "sand"
    var near := detail!="performance" and nearby(point,24.)
    var count := 2 if near and weather in ["dry","sand","snow"] else 1
    if trail_texture==null:
        trail_texture = make_trail_texture()
    var profile: Array = TRAIL_PROFILES[weather]
    var flat := Vector3(travel.x,0.,travel.z).normalized()
    var wind := Vector3(landscape.wind.x,0.,landscape.wind.y)*float(landscape.breeze)*.48
    for i in mini(count,mini(cap-active_trails,TRAIL_SHARING_LIMIT-live.size())):
        # One grounded burst and one translucent, trailing veil near the
        # player. Both share the age, distance and allocation budget.
        var veil := i==1
        var lateral := flat.cross(Vector3.UP)*(-.30 if not veil else .29)
        var at := Vector3(point.x,grade,point.z)+lateral-flat*(.46 if veil else 0.)
        at.y = terrain.surface_height(at)
        at.y += .39 if veil else (.15 if weather in ["damp","wet_road"] else .24)
        var lift := float(profile[3])*(1.25 if veil else 1.)
        var velocity := wind*(1.32 if veil else (.68 if weather in ["damp","wet_road"] else 1.))-flat*(.44 if veil else .28)+lateral*.8+Vector3.UP*lift
        var width := float(profile[1])*(1.12 if veil else 1.)
        var color: Color = profile[0]
        if veil:
            color = color.lightened(.14)
        color.a *= .47 if veil else (1. if near else .76)
        emit_piece(ground_trail,at,color,width,velocity,float(profile[2])*(1.33 if veil else 1.))
        active_trails += 1
        var item: Dictionary = live.back()
        item["profile"] = weather
        item["veil"] = veil
        item["trail_aspect"] = .38 if weather in ["damp","wet_road","grit"] else .54
        item.node.scale = Vector3(width,width*item.trail_aspect,width)
        item.node.material_override.albedo_color.a = 0.
        item.node.visibility_range_end = radius

## The camera does not own persistent world cues. Only lingering brief flashes
## are cleared on pause or eye/overhead handoff; leaving the field clears all.
func clear_view_effects(clear_world := false) -> void:
    light_left = 0.
    if lamp:
        lamp.light_energy = 0.
    for i in range(live.size()-1,-1,-1):
        var item: Dictionary = live[i]
        if clear_world or (item.node.mesh==plume and item.life<=.15):
            recycle(i)

func advance(dt: float) -> void:
    if light_left>0:
        light_left = maxf(0.,light_left-dt)
        lamp.light_energy = light_left*52.
    for i in range(live.size()-1,-1,-1):
        var item: Dictionary = live[i]
        item.left -= dt
        if item.left<=0:
            if item.node.mesh==brass:
                sound("brass",item.node.global_position)
            recycle(i)
            continue
        var node: MeshInstance3D = item.node
        var progress: float = 1.0-item.left/item.life
        if node.mesh in [chip,flake,splinter] or node.mesh==brass:
            item.velocity.y -= dt*9.8
            node.rotate_x(dt*(23. if node.mesh==brass else 4.))
        if node.mesh==plume:
            node.scale = Vector3.ONE*item.size*(1+progress*1.7)
        if node.mesh==ground_trail:
            var width: float = item.size*(1.+progress*(1.22 if item.veil else .94))
            node.scale = Vector3(width,width*(item.trail_aspect+progress*.12),width)
            node.position += item.velocity*dt*(1.-.58*progress)
            node.material_override.albedo_color.a = item.opacity*smoothstep(0.,.27 if item.veil else .15,progress)*(1.-smoothstep(.22,1.,progress))
            continue
        node.position += item.velocity*dt
        node.material_override.albedo_color.a = item.opacity*minf(1.0,(1-progress)*3)
