extends RefCounted
## Optional shared library. The unit owns posture, reload, hit and firing decisions.
const PATH := "res://assets/local_detail/phase4/motions.res"
var player: AnimationPlayer
var rig: Skeleton3D
var weapon: MeshInstance3D
var arms := []
var spine := -1
var grip := -1
var support := -1
var posture := -1
var hold := 0.0
var action := ""
var reload_active := false
var last_shot := -1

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
    if view.muzzle:
        view.muzzle.reparent(weapon,false)
        view.muzzle.position = Vector3(-0.125,1.392,0.665)
    spine = rig.find_bone("mixamorig_Spine")
    for side in ["Left","Right"]:
        var arm := rig.find_bone("mixamorig_"+side+"Arm")
        var elbow := rig.find_bone("mixamorig_"+side+"ForeArm")
        if arm>=0 and elbow>=0:
            arms.append(Vector2i(arm,elbow))
    player.mixer_applied.connect(align_weapon)
    return true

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
    if player.current_animation in ["ops/back","ops/right","ops/low_reload"]:
        clear_elbows()
    var a := rig.get_bone_global_pose(grip).origin
    var b := rig.get_bone_global_pose(support).origin
    var axis := b-a
    if reload_active or axis.length()<0.12 or axis.z<0.08:
        axis = Vector3(0,-0.08,1)
    var basis := Basis.looking_at(-axis.normalized(),Vector3.UP)
    weapon.transform = Transform3D(basis,a-basis*Vector3(-0.125,1.306,0.246))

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
        action = "flat_fire" if stance==2 else "fire"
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
        start(key,clampf(speed/pace,0.65,1.45))

func death(direction: Vector3, stance: int) -> String:
    if stance!=0:
        return "ops/low_die" if stance==1 else "ops/flat_die"
    if direction.is_zero_approx():
        return "fall"
    if direction.z>absf(direction.x):
        return "ops/back"
    return "ops/right" if direction.x>absf(direction.z) else "ops/die"
