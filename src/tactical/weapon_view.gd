extends Node3D
## Camera-only geometry. Never participates in hit tests.
var hand: Node3D
var sleeve: MeshInstance3D
const Parts = preload("res://src/tactical/weapon_parts.gd")
var rifle: MeshInstance3D
var sight: MeshInstance3D
var flash: MeshInstance3D
var flash_time := 0.0
var slot := -1
var elapsed := 0.0
var ads := 0.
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

func field_sleeve() -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var cloth := StandardMaterial3D.new()
    cloth.roughness = .93
    cloth.vertex_color_use_as_albedo = true
    cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
    surface.set_material(cloth)
    # Elbow to cuff. Narrow folds and a darker wrist binding.
    var folds := [[0.,.067],[.26,.064],[.49,.058],[.54,.061],[.58,.054],[.64,.059],[.72,.051],[.77,.055],[.83,.043],[.84,.044],[.98,.041],[1.,.035]]
    for i in folds.size():
        for j in 18:
            var angle := TAU*j/18.
            var t: float = folds[i][0]
            var r: float = folds[i][1]*(1.+.043*sin(5.*angle+t*8.))
            var dye := Color(.066,.077,.061) if i<9 else Color(.025,.031,.026)
            surface.set_color(dye*(.86+.13*cos(angle*3.+i)))
            surface.add_vertex(Vector3(cos(angle)*r,t-.5,sin(angle)*r*.92))
            if i>0:
                var a := (i-1)*18+j
                var b := (i-1)*18+(j+1)%18
                for index in [a,b,a+18,b,b+18,a+18]:
                    surface.add_index(index)
    surface.generate_normals()
    return surface.commit()

func build(unit) -> void:
    previous = unit.shots_fired
    rifle = MeshInstance3D.new()
    rifle.rotation.y = PI
    rifle.position = Vector3(-0.125,-1.39,0.24)
    rifle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(rifle)
    sight = MeshInstance3D.new()
    sight.mesh = Parts.mesh("optic")
    sight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    rifle.add_child(sight)
    flash = MeshInstance3D.new()
    var flare := SphereMesh.new()
    flare.radius = .019
    flare.height = .11
    flash.mesh = flare
    flash.rotation.x = PI*.5
    flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var flame := StandardMaterial3D.new()
    flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    flame.albedo_color = Color(1.,.76,.35,.72)
    flash.material_override = flame
    flash.hide()
    rifle.add_child(flash)
    var cloth := Color(0.125,0.145,0.145)
    var glove := Color(0.065,0.078,0.085)
    sleeve = MeshInstance3D.new()
    sleeve.mesh = field_sleeve()
    sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(sleeve)
    hand = Node3D.new()
    add_child(hand)
    # One support-hand transform for the rifle, pistol and magazine reach.
    var palm := piece(Vector3.ZERO,Vector3(.063,.046,.11),glove,Vector3(0,0,.3))
    palm.reparent(hand,false)
    for i in 4:
        var finger := piece(Vector3(.021,.012,-.034+i*.021),Vector3(.048,.014,.019),glove,Vector3(.12,0,.24))
        finger.reparent(hand,false)
        var tip := piece(Vector3(.04,.025,-.034+i*.021),Vector3(.016,.021,.018),glove,Vector3(.12,0,.23))
        tip.reparent(hand,false)
    var thumb := piece(Vector3(-.012,.022,-.002),Vector3(.021,.026,.068),glove,Vector3(.36,.06,.17))
    thumb.reparent(hand,false)
    var cuff := piece(Vector3(-.017,-.024,.051),Vector3(.077,.064,.088),Color(.047,.052,.051),Vector3(.92,0,-.48))
    cuff.reparent(hand,false)
    piece(Vector3(.062,-.178,.05),Vector3(.11,.145,.115),cloth,Vector3(.49,0,.42))
    piece(Vector3(.018,-.098,.008),Vector3(.085,.07,.09),glove,Vector3(.13,0,.33))

func update_pose(unit, dt: float) -> void:
    var profile: Dictionary = unit.kit.handling()
    if slot!=unit.kit.slot:
        slot = unit.kit.slot
        elapsed = 0.
        kick = 0.
        rifle.mesh = unit.presentation.motion.weapon.mesh if unit.presentation and unit.presentation.motion else Parts.mesh("service_rifle" if slot==0 else "sidearm")
        rifle.position = Vector3(-.084,-1.425,.149) if slot==0 else Vector3(-.125,-1.37,.196)
        sight.visible = slot==0 and unit.kit.variant=="observer"
        flash.position = Parts.socket(profile.muzzle)+Vector3.BACK*.05
    elapsed += dt
    var pace := clampf(unit.velocity.length()/4.0,0,1)
    phase += dt*pace*11
    if previous!=unit.shots_fired:
        kick = 1
        flash_time = .039
        previous = unit.shots_fired
    flash.visible = flash_time>0.
    flash_time = maxf(0.,flash_time-dt)
    kick = move_toward(kick,0,dt*profile.recover)
    var reload_phase := 0.0
    if unit.kit.remaining>0:
        reload_phase = sin(PI*unit.kit.remaining/unit.kit.rule().reload)
    var dip := maxf(reload_phase,1.0-minf(1,elapsed*4))
    var sway: float = 0.002+unit.suppression*0.006
    var settle := clampf(1.-pace,0.,1.)*(1.-dip)
    position = Vector3(.094-.022*settle+sin(phase)*pace*.012,-.115+dip*.035+cos(phase*2)*pace*.006+sin(elapsed*2)*sway,-.245+kick*profile.kick)
    rotation = Vector3(.054+kick*profile.rise-dip*.16,.095,-.02+dip*.58)
    ads = move_toward(ads,1. if unit.kit.fire.aiming and unit.kit.remaining<=0 else 0.,dt*6.)
    position = position.lerp(Vector3(0,-.07 if slot==0 else -.052,-.29),ads)
    rotation = rotation.lerp(Vector3(kick*profile.rise,0,0),ads)
    hand.position = (Vector3(-.019,-.088,-.321) if slot==0 else Vector3(-.026,-.084,-.059))+Vector3(-.028,-.059,.117)*reload_phase
    var elbow := Vector3(-.21,-.27,.015)
    var wrist := hand.position+Vector3(-.017,-.024,.052)
    sleeve.position = elbow.lerp(wrist,.5)
    sleeve.basis = Basis.looking_at(wrist-elbow)*Basis(Vector3.RIGHT,-PI/2.)
    sleeve.scale = Vector3(1.,wrist.distance_to(elbow),1.)
