extends RefCounted
## Optional shared library. The unit owns posture, reload, hit and firing decisions.
const PATH := "res://assets/local_detail/phase4/motions.res"
var player: AnimationPlayer
var rig: Skeleton3D
var weapon: MeshInstance3D
const Parts = preload("res://src/tactical/weapon_parts.gd")
var original: Mesh
const Detail = preload("res://src/tactical/arm_view.gd")
var close_arm: Detail
var detail_possible := false
var optic: MeshInstance3D
var port: Marker3D
var muzzle: Node3D
var slot := -1
var variant := ""
const CLEARANCE := ["ops/back","ops/right","ops/low_reload"]
const AIM_POSES := ["ops/aim","ops/fire","ops/low","ops/flat","ops/flat_fire"]
var close_pose := true
var arms := []
var spine := -1
var grip := -1
var support := -1
var posture := -1
var hold := 0.0
var action := ""
var reload_active := false
var last_shot := -1
var lift := 0.
var stride := 1.
var elevation := 0.

func bind(view: Node3D) -> bool:
    if OS.get_environment("FIELD_MOTION_OFF")=="1" or OS.get_environment("FIELD_PORTABLE")=="1" or not ResourceLoader.exists(PATH):
        return false
    player = view.player
    var weapons := view.find_children("Carbine","MeshInstance3D",true,false)
    weapon = weapons[0] if weapons else null
    if not weapon:
        return false
    rig = view.find_children("*","Skeleton3D",true,false)[0]
    grip = rig.find_bone("mixamorig_RightHand")
    support = rig.find_bone("mixamorig_LeftHand")
    if grip<0 or support<0:
        return false
    var library := load(PATH) as AnimationLibrary
    if not library or library.get_animation_list().size()!=24:
        return false
    player.add_animation_library("ops",library)
    weapon.hide()
    var copy := MeshInstance3D.new()
    copy.mesh = weapon.mesh
    rig.get_parent().add_child(copy)
    weapon = copy
    original = weapon.mesh
    detail_possible = DisplayServer.get_name()!="headless" and Detail.available()
    port = Marker3D.new()
    port.name = "EjectionPort"
    weapon.add_child(port)
    muzzle = view.muzzle
    if view.muzzle:
        view.muzzle.reparent(weapon,false)
        view.muzzle.position = Vector3(-0.125,1.392,0.665)
    spine = rig.find_bone("mixamorig_Spine")
    for side in ["Left","Right"]:
        var arm := rig.find_bone("mixamorig_"+side+"Arm")
        var elbow := rig.find_bone("mixamorig_"+side+"ForeArm")
        if arm>=0 and elbow>=0:
            arms.append(Vector2i(arm,elbow))
    equip(view.get_parent().kit)
    player.mixer_applied.connect(align_weapon)
    return true

func equip(kit) -> void:
    if slot==kit.slot and variant==kit.variant:
        return
    release_detail()
    variant = kit.variant
    slot = kit.slot
    var profile: Dictionary = kit.handling()
    weapon.mesh = original if slot==0 else Parts.mesh("sidearm")
    if variant=="observer" and not optic:
        optic = MeshInstance3D.new()
        optic.mesh = Parts.mesh("optic")
        optic.visibility_range_end = 42
        weapon.add_child(optic)
    if optic:
        optic.visible = slot==0 and variant=="observer"
    if muzzle:
        muzzle.position = Parts.socket(profile.muzzle)
    port.position = Parts.socket(profile.eject)

# Share the hero assembly within arm's reach. The outer cutoff prevents
# repeated scene allocation while a camera hovers over the inner threshold.
func release_detail() -> void:
    if close_arm:
        close_arm.hide()
        close_arm.queue_free()
        close_arm = null
        weapon.layers = 1
        weapon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        if optic:
            optic.visible = slot==0 and variant=="observer"
        if muzzle:
            muzzle.position = Parts.socket(weapon_profile.muzzle)
        port.position = Parts.socket(weapon_profile.eject)

var weapon_profile: Dictionary

func detail_step(unit, squared: float, dt: float) -> void:
    if not detail_possible:
        return
    if squared>81. or not unit.visible or not player.active:
        release_detail()
        return
    if not close_arm and squared<36.:
        weapon_profile = unit.kit.handling()
        close_arm = Detail.new()
        close_arm.world = true
        weapon.add_child(close_arm)
        close_arm.build(unit)
        close_arm.rotation.y = PI
        close_arm.position = Vector3(-.111,1.393,.264) if slot==0 else Vector3(-.117,1.374,.242)
        weapon.layers = 0
        weapon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
        if optic:
            optic.hide()
        if muzzle:
            muzzle.position = close_arm.transform*close_arm.muzzle.position
        port.position = close_arm.transform*close_arm.port.position
    if close_arm:
        close_arm.update_pose(unit,dt)

# Apply after blending, before the weapon follows the corrected grip.
func clear_elbows() -> void:
    if spine<0 or arms.size()!=2:
        return
    var low := rig.get_bone_global_pose(spine).origin
    var chest := (rig.get_bone_global_pose(arms[0].x).origin+rig.get_bone_global_pose(arms[1].x).origin)*0.5
    for pair in arms:
        var upper := rig.get_bone_global_pose(pair.x)
        var elbow := rig.get_bone_global_pose(pair.y).origin
        var radial := elbow-Geometry3D.get_closest_point_to_segment(elbow,low,chest)
        if radial.length()>=0.165:
            continue
        var outward := (upper.origin-chest).normalized()
        var goal := elbow+(radial.normalized()+outward).normalized()*(0.165-radial.length())
        var q := Quaternion((elbow-upper.origin).normalized(),(goal-upper.origin).normalized())
        upper.basis = Basis(Quaternion.IDENTITY.slerp(q,minf(1.0,0.36/maxf(0.001,q.get_angle()))))*upper.basis
        rig.set_bone_global_pose(pair.x,upper)

func align_weapon() -> void:
    if not is_instance_valid(weapon):
        return
    var clip := player.current_animation
    if clip in CLEARANCE or (close_pose and clip in AIM_POSES):
        clear_elbows()
    var a := rig.get_bone_global_pose(grip).origin
    var b := rig.get_bone_global_pose(support).origin
    var axis := b-a
    if axis.length()<0.12 or axis.z<0.08:
        axis = Vector3(0,-0.08,1)
    elif reload_active:
        var fraction := player.current_animation_position/maxf(.001,player.current_animation_length)
        axis = axis.normalized().lerp(Vector3(0,-.16,1),smoothstep(0.,.14,fraction)*(1.-smoothstep(.84,1.,fraction)))
    elif clip in AIM_POSES:
        axis = axis.normalized().lerp(Vector3.BACK,.68 if posture==2 else .54)
    var basis := Basis.looking_at(-axis.normalized(),Vector3.UP)
    if close_pose and clip in AIM_POSES and not reload_active:
        basis = basis.rotated(basis.x,-(lift+elevation))
    var handle := Vector3(-.121,1.318,.246) if slot==0 else Vector3(-.125,1.314,.233)
    weapon.transform = Transform3D(basis,a-basis*handle)
    if close_pose and not reload_active and clip in AIM_POSES:
        if slot==1:
            brace(a+basis*Vector3(.045,.012,.032))
        else:
            var anchor := a+basis*Vector3(.035,.071,.257)
            brace(b+((anchor-b)*.82).limit_length(.08))

func brace(point: Vector3) -> void:
    if arms.is_empty():
        return
    # Solve the off hand in the existing bend plane, retaining bone lengths.
    var pair: Vector2i = arms[0]
    var upper := rig.get_bone_global_pose(pair.x)
    var elbow := rig.get_bone_global_pose(pair.y)
    var hand := rig.get_bone_global_pose(support).origin
    var reach := point-upper.origin
    var first := upper.origin.distance_to(elbow.origin)
    var second := elbow.origin.distance_to(hand)
    var d := clampf(reach.length(),absf(first-second)+.001,first+second-.001)
    var axis := reach.normalized()
    var bend := (elbow.origin-upper.origin).slide(axis).normalized()
    if bend.is_zero_approx() or axis.is_zero_approx():
        return
    var along := (d*d+first*first-second*second)/(2*d)
    var desired := axis*along+bend*sqrt(maxf(0.,first*first-along*along))
    upper.basis = Basis(Quaternion((elbow.origin-upper.origin).normalized(),desired.normalized()))*upper.basis
    rig.set_bone_global_pose(pair.x,upper)
    elbow = rig.get_bone_global_pose(pair.y)
    hand = rig.get_bone_global_pose(support).origin
    elbow.basis = Basis(Quaternion((hand-elbow.origin).normalized(),(point-elbow.origin).normalized()))*elbow.basis
    rig.set_bone_global_pose(pair.y,elbow)

func start(key: String, speed := 1.0, fade := 0.12, restart := false) -> void:
    var path := "ops/"+key
    if restart or player.current_animation!=path:
        player.play(path,fade)
        if restart:
            player.seek(0)
    player.speed_scale = speed

func hit() -> void:
    if posture==0 and not reload_active:
        action = "hit"
        hold = 0.31
        start(action,1.15,0.055,true)

func step(unit, speed: float, dt: float) -> void:
    if close_pose and unit.kit.fire:
        var state = unit.kit.fire
        lift = state.impulse*unit.kit.handling().rise*exp(-state.age*12.)
        var pitch := 0.
        if unit.possessed and unit.aim_point.is_finite():
            var line: Vector3 = unit.aim_point-unit.position-Vector3.UP*1.35
            pitch = clampf(atan2(line.y,Vector2(line.x,line.z).length()),-.47,.47)
        elevation = lerpf(elevation,pitch,1.-exp(-dt*18.))
    var stance: int = unit.kit.posture
    var moving := speed>0.1
    var shot: bool = last_shot>=0 and unit.shots_fired!=last_shot
    last_shot = unit.shots_fired
    hold = maxf(0,hold-dt)
    if stance!=posture:
        hold = 0
        reload_active = false
        if posture>=0 and (stance==2 or posture==2):
            action = "down" if stance==2 else "up"
            hold = 0.82
        posture = stance
    if unit.kit.remaining>0:
        var key: String = ["reload","low_reload","flat_reload"][stance]
        if stance==0 and moving:
            key = "run_reload" if speed>3.2 else "walk_reload"
        var duration: float = unit.kit.rule().reload
        var length := player.get_animation("ops/"+key).length
        var changed := player.current_animation!="ops/"+key
        reload_active = true
        hold = 0
        start(key,length/duration)
        if changed or absf(player.current_animation_position/length-(1.0-unit.kit.remaining/duration))>0.08:
            player.seek(length*(1.0-unit.kit.remaining/duration))
        return
    reload_active = false
    if shot and stance!=1 and not moving:
        action = "flat_fire" if stance==2 else unit.kit.handling().action
        hold = 0.22
        start(action,1.0,0.045,true)
    if hold>0:
        if action in ["up","down"]:
            start(action,2.15)
        return
    if not moving:
        var aim: bool = unit.possessed or unit.target!=null or unit.cooldown_left>0
        start(["aim" if aim else "ready","low","flat"][stance])
    else:
        var key: String = ["dash" if speed>5.3 else ("run" if speed>3.1 else "march"),"sneak","crawl"][stance]
        var pace: float = {"dash":6.4,"run":4.2,"march":1.8,"sneak":1.65,"crawl":0.95}[key]
        stride = lerpf(stride,clampf(speed/pace,.43,1.6),1.-exp(-dt*17.))
        start(key,stride,.16 if stance!=0 else .105)

func death(direction: Vector3, stance: int) -> String:
    if stance!=0:
        return "ops/low_die" if stance==1 else "ops/flat_die"
    if direction.is_zero_approx():
        return "fall"
    if direction.z>absf(direction.x):
        return "ops/back"
    return "ops/right" if direction.x>absf(direction.z) else "ops/die"
