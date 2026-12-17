extends Node3D
## Camera-only geometry. Never participates in hit tests.
var hand: Node3D
var elapsed := 0.0
var kick := 0.0
var previous := 0
var phase := 0.0

func piece(at: Vector3, size: Vector3, tint: Color, angle: Vector3) -> MeshInstance3D:
    var part := MeshInstance3D.new()
    var shape := SphereMesh.new()
    shape.radial_segments = 12
    shape.rings = 6
    var mat := StandardMaterial3D.new()
    mat.albedo_color = tint
    mat.roughness = 0.85
    part.mesh = shape
    part.material_override = mat
    part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    part.scale = size
    part.position = at
    part.rotation = angle
    add_child(part)
    return part

func build(unit) -> void:
    previous = unit.shots_fired
    var rifle := MeshInstance3D.new()
    var source = unit.presentation.motion.weapon
    rifle.mesh = source.mesh
    rifle.rotation.y = PI
    rifle.position = Vector3(-0.125,-1.39,0.24)
    rifle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(rifle)
    var cloth := Color(0.125,0.145,0.145)
    var glove := Color(0.065,0.078,0.085)
    piece(Vector3(-0.115,-0.175,-0.11),Vector3(.11,.185,.115),cloth,Vector3(.98,0,-.52))
    hand = piece(Vector3(-.029,-.056,-.246),Vector3(.09,.072,.09),glove,Vector3(.76,0,-.25))
    piece(Vector3(.062,-.178,.05),Vector3(.11,.145,.115),cloth,Vector3(.49,0,.42))
    piece(Vector3(.018,-.098,.008),Vector3(.085,.07,.09),glove,Vector3(.13,0,.33))

func update_pose(unit, dt: float) -> void:
    elapsed += dt
    var pace := clampf(unit.velocity.length()/4.0,0,1)
    phase += dt*pace*11
    if previous!=unit.shots_fired:
        kick = 1
        previous = unit.shots_fired
    kick = move_toward(kick,0,dt*6)
    var reload_phase := 0.0
    if unit.kit.remaining>0:
        reload_phase = sin(PI*unit.kit.remaining/unit.kit.rule().reload)
    var dip := maxf(reload_phase,1.0-minf(1,elapsed*4))
    var sway: float = 0.002+unit.suppression*0.006
    position = Vector3(.086+sin(phase)*pace*.012,-.115+dip*.035+cos(phase*2)*pace*.006+sin(elapsed*2)*sway,-.245+kick*.025)
    rotation = Vector3(.12+kick*.09-dip*.16,.12,-.04+dip*.58)
    hand.position = Vector3(-.029,-.056,-.246)+Vector3(-.03,-.068,.15)*reload_phase
