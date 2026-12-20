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
var palm := -1
var posture := -1
const StanceWindows := preload("res://src/tactical/operator_stance_windows.gd")
static var stance_windows: StanceWindows
var hold := 0.0
var action := ""
var reload_active := false
var last_shot := -1
var lift := 0.
var stride := 1.
var elevation := 0.

const Limbs = preload("res://src/tactical/limb_pose.gd")
const Finish = preload("res://src/tactical/arm_finish.gd")
var feet: Limbs
var frame_dt := 0.
var _sample_speed := 0.
var direction := Vector3.BACK
var twist := 0.
var pivot_yaw_delta := 0.
var intent := 0.
var lean := 0.
var flinch := 0.
var travel := 0.
var draw := 0.
var profile: Dictionary
var _grip_socket := Vector3.ZERO
var _brace_socket := Vector3.ZERO
var _reach_socket := Vector3.ZERO
var _mount_socket := Vector3.ZERO
var handgun := false
var falling := false
var foot_weight := 0.
var aim_tracks := {}
var target_point := Vector3.INF
const Continuity := preload("res://src/tactical/operator_stride_continuity.gd")
var gait_state := Continuity.new()
var upper_action := 0.
var wound := 0.

func face(view: Node3D, unit, motion: Vector3, dt: float) -> float:
    var speed := motion.length()
    _sample_speed = speed
    target_point = Vector3.INF
    var contact = unit.target if is_instance_valid(unit.target) else unit.tracked
    if unit.possessed and unit.aim_point.is_finite():
        target_point = unit.aim_point
    elif is_instance_valid(contact) and contact.deployed():
        target_point = contact.position+Vector3.UP*contact.kit.eye_height()
    var has_aim := target_point.is_finite()
    var line: Vector3 = target_point-unit.position if has_aim else motion
    var heading := view.rotation.y
    var active := speed>.1
    if active:
        heading = atan2(-motion.x,-motion.z)
    var yaw := heading
    if has_aim and line.x*line.x+line.z*line.z>.0001:
        yaw = atan2(-line.x,-line.z)
        if active and speed<5.3 and unit.kit.posture!=2:
            heading = yaw+clampf(angle_difference(yaw,heading),-.45,.45)
        elif not active:
            heading = yaw
    var prior_heading := view.rotation.y
    view.rotation.y = rotate_toward(prior_heading,heading,dt*(7.8 if active else 5.2))
    var gain := 1.-exp(-dt*17.)
    pivot_yaw_delta = 0. if active else angle_difference(prior_heading,view.rotation.y)
    var local := motion.normalized().rotated(Vector3.UP,-view.rotation.y-PI) if active else Vector3.BACK
    direction = direction.lerp(local,gain)
    twist = lerpf(twist,clampf(angle_difference(view.rotation.y,yaw),-.54,.54) if has_aim else 0.,gain)
    var alert: bool = has_aim or unit.kit.fire.aiming or unit.cooldown_left>0
    var target := 1. if alert else clampf(unit.suppression*1.6,0.,.6)
    intent = lerpf(intent,target,gain)
    var accel := clampf((speed-travel)*.044,-.08,.13)
    travel = lerpf(travel,speed,1.-exp(-dt*10.))
    lean = lerpf(lean,accel+unit.suppression*.1,gain)
    wound = lerpf(wound,1. if unit.medical.state=="wounded" else 0.,gain)
    flinch *= exp(-dt*9.)
    draw = maxf(0.,draw-dt)
    return speed

func correct_body(clip: String) -> void:
    if falling or posture<0 or not close_pose or frame_dt<=0.:
        return
    var unit = view_node.get_parent()
    var field = unit.get_parent()
    var dt := frame_dt
    var transitional := clip in ["ops/down","ops/up"]
    var grounded: bool = posture!=2 and not transitional and not unit.seated
    if foot_weight>0. or feet.influence>.01:
        feet.plant(field,dt,_sample_speed,foot_weight if grounded else 0.,direction.x,direction.z,pivot_yaw_delta,posture==0)
    var amount := (1.-smoothstep(.0,.2,draw)) if draw>0. else 1.
    var active := not transitional and not reload_active and clip!="ops/hit"
    var mask := intent*amount if active and posture==0 and _sample_speed>.1 else 0.
    upper_action = lerpf(upper_action,mask,1.-exp(-dt*19.))
    if upper_action>.01 and active:
        var aim := player.get_animation("ops/aim")
        var time := fmod(player.current_animation_position,aim.length)
        for bone in aim_tracks:
            var q := aim.rotation_track_interpolate(aim_tracks[bone],time)
            rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(q,upper_action).normalized())
    if spine>=0 and not transitional:
        var body := rig.get_bone_global_pose(spine)
        var limp := .0
        if unit.medical.zone=="leg":
            limp = .07*sin(TAU*player.current_animation_position/maxf(player.current_animation_length,.01))*wound
        var bend := lean+(.045*wound if unit.medical.zone!="leg" else 0.)-flinch*.09
        var angles := Vector3(bend-elevation*.35,twist,limp+flinch*.052)
        body.basis = Basis.from_euler(angles*(.23 if posture==2 else 1.))*body.basis
        Limbs.orient(rig,spine,body.basis)

var view_node: Node3D
static var fabrics := {}
const FabricFinish := preload("res://src/tactical/operator_fabric_finish.gd")
func bind_fabric(view: Node3D) -> void:
    var use_finish := FabricFinish.FLAG in OS.get_cmdline_user_args()
    for part in view.find_children("*","MeshInstance3D",true,false):
        if not part.skin or not part.mesh:
            continue
        for i in part.mesh.get_surface_count():
            var mat = part.get_active_material(i)
            if not mat is StandardMaterial3D or not mat.normal_enabled:
                continue
            if use_finish:
                var pilot := FabricFinish.from_source(mat)
                if pilot:
                    part.set_surface_override_material(i,pilot)
                    continue
            if not fabrics.has(mat):
                var finish: StandardMaterial3D = mat.duplicate()
                var helmet: bool = mat.resource_name.begins_with("HeadGear")
                finish.roughness = .64 if helmet else .89
                finish.metallic_specular = .38 if helmet else .21
                finish.normal_scale = .84 if helmet else .72
                finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
                fabrics[mat] = finish
            part.set_surface_override_material(i,fabrics[mat])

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
    palm = rig.find_bone("mixamorig_LeftHandMiddle1")
    if grip<0 or support<0:
        return false
    var library := load(PATH) as AnimationLibrary
    if not library or library.get_animation_list().size()!=24:
        return false
    player.add_animation_library("ops",library)
    if not stance_windows:
        stance_windows=StanceWindows.new(player)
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
    view_node = view
    feet = Limbs.new(rig)
    var aim := library.get_animation("aim")
    for t in aim.get_track_count():
        var label := String(aim.track_get_path(t).get_subname(0))
        if label.ends_with("Arm") or label.ends_with("Shoulder") or label.ends_with("Hand"):
            var bone := rig.find_bone(label)
            if bone>=0:
                aim_tracks[bone] = t
    bind_fabric(view)
    equip(view.get_parent().kit)
    player.mixer_applied.connect(on_mixed)
    return true

func equip(kit) -> void:
    if slot==kit.slot and variant==kit.variant:
        return
    release_detail()
    variant = kit.variant
    slot = kit.slot
    var rule: Dictionary = kit.handling()
    var family: Dictionary = Finish.library[rule.family]
    profile = family.pose
    _grip_socket = Parts.socket(profile.grip)
    _brace_socket = Parts.socket(profile.brace)
    _reach_socket = Parts.socket(profile.reach)
    _mount_socket = Parts.socket(profile.mount)
    handgun = family.source=="pistol"
    draw = profile.draw
    weapon.mesh = Parts.mesh("sidearm") if handgun else original
    if variant=="observer" and not optic:
        optic = MeshInstance3D.new()
        optic.mesh = Parts.mesh("optic")
        optic.visibility_range_end = 42
        weapon.add_child(optic)
    if optic:
        optic.visible = slot==0 and variant=="observer"
    if muzzle:
        muzzle.position = Parts.socket(rule.muzzle)
    port.position = Parts.socket(rule.eject)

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
        close_arm.position = _mount_socket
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
        var radius := radial.length()
        if radius>=0.165:
            continue
        var outward := (upper.origin-chest).normalized()
        var goal := elbow+(radial.normalized()+outward).normalized()*(0.165-radius)
        var q := Quaternion((elbow-upper.origin).normalized(),(goal-upper.origin).normalized())
        upper.basis = Basis(Quaternion.IDENTITY.slerp(q,minf(1.0,0.36/maxf(0.001,q.get_angle()))))*upper.basis
        Limbs.orient(rig,pair.x,upper.basis)

# A cross-fade can emit mixer_applied more than once in a single advance.
# Keep seeking and casualty playback working outside normal motion samples.
func on_mixed() -> void:
    if frame_dt<=0.:
        align_weapon()

func sample(dt: float) -> void:
    frame_dt = dt
    player.advance(dt)
    align_weapon()
    frame_dt = 0.

func align_weapon() -> void:
    if not is_instance_valid(weapon):
        return
    var clip := player.current_animation
    correct_body(clip)
    if clip in CLEARANCE or (close_pose and clip in AIM_POSES):
        clear_elbows()
    var a := rig.get_bone_global_pose(grip).origin
    var b := rig.get_bone_global_pose(support).origin
    var axis := b-a
    if axis.length()<.12 or axis.z<.08:
        axis = Vector3(0,-.08,1)
    var working := not falling and posture>=0 and clip not in ["ops/hit","ops/up","ops/down"]
    var detailed := working and close_pose and arms.size()==2
    var aim := maxf(intent,1. if clip in ["ops/aim","ops/fire","ops/flat_fire"] else 0.)
    var low := smoothstep(0.,.28,draw)
    var reload := 0.
    if reload_active:
        var fraction := player.current_animation_position/maxf(.001,player.current_animation_length)
        reload = smoothstep(0.,.2,fraction)*(1.-smoothstep(.78,1.,fraction))
    var pitch := elevation+lift-lerpf(float(profile.rest),0.,aim)-low*.67-reload*.24
    if working:
        var swing := twist if close_pose else 0.
        var direction_basis := Basis(Vector3.UP,swing)*Basis(Vector3.RIGHT,-pitch)
        var follow := 1. if handgun else lerpf(.56,1.,aim)
        axis = axis.normalized().lerp(direction_basis.z,maxf(follow,maxf(reload,low)))
        if detailed and (handgun or aim>.01) and clip not in ["ops/crawl","ops/dash"]:
            var shoulder := rig.get_bone_global_pose(arms[1].x).origin
            var reach := _reach_socket
            reach.z -= low*.10+reload*.12
            reach.y -= low*.13
            var anchor := shoulder+direction_basis*reach
            var strength := (1. if handgun else aim*.84)*(1.-reload*.7)
            if posture==2:
                strength *= .48
            var hand := rig.get_bone_global_pose(grip)
            Limbs.solve(rig,arms[1].x,arms[1].y,grip,a.lerp(anchor,strength),Vector3(-.6,-1,0))
            a = rig.get_bone_global_pose(grip).origin
            Limbs.orient(rig,grip,hand.basis)
    var basis := Basis.looking_at(-axis.normalized(),Vector3.UP)
    var handle := _grip_socket
    weapon.transform = Transform3D(basis,a-basis*handle)
    if detailed and clip!="ops/crawl":
        var anchor := a+basis*_brace_socket
        var strength := (1.-reload)*(1.-low) if not handgun else (1.-reload)*(1.-low*.7)
        var hand := rig.get_bone_global_pose(support)
        var goal := b.lerp(anchor,strength)
        if reload>0. and close_arm and palm>=0:
            # Follow the actual extracted magazine, including each family's
            # different withdrawal direction, without driving reload timing.
            var mag: MeshInstance3D = close_arm.parts[close_arm.family.magazine[0]]
            var center := rig.to_local(mag.to_global(mag.get_aabb().get_center()))
            var offset := rig.get_bone_global_pose(palm).origin-b
            goal = goal.lerp(center-offset*.82+Vector3(.018,-.014,0),reload)
        Limbs.solve(rig,arms[0].x,arms[0].y,support,goal,Vector3(.6,-1,0))
        Limbs.orient(rig,support,hand.basis)

func start(key: String, speed := 1.0, fade := 0.12, restart := false) -> void:
    var path := "ops/"+key
    if restart or player.current_animation!=path:
        player.play(path,fade)
        if restart:
            player.seek(0)
    player.speed_scale = speed

const LOCOMOTION_CLIPS := {
    "dash": &"ops/dash", "run": &"ops/run", "march": &"ops/march",
    "sneak": &"ops/sneak", "crawl": &"ops/crawl",
}
const LOCOMOTION_PACE := {
    "dash": 6.4, "run": 4.2, "march": 1.8, "sneak": 1.65, "crawl": .95,
}

func start_locomotion(key: String, speed: float, fade: float) -> void:
    var next: StringName = LOCOMOTION_CLIPS[key]
    var previous := player.current_animation
    if previous==next:
        player.speed_scale=speed
        return
    var phase := -1.
    if previous in Continuity.STANDING and next in Continuity.STANDING:
        phase=Continuity.transfer_phase(previous,next,
            player.current_animation_position,player.current_animation_length)
    player.play(next,fade)
    player.speed_scale=speed
    if phase>=0.:
        var clip := player.get_animation(next)
        if clip.loop_mode==Animation.LOOP_LINEAR:
            # Change the playback cursor, not the current mixed pose.
            player.seek(phase*clip.length,false)

func resume_pose(unit) -> void:
    posture=unit.kit.posture
    hold=0.
    action=""
    gait_state.moving=false
    gait_state.band="march"
    stride=1.
    feet.release()

func hit() -> void:
    flinch = 1.
    if posture==0 and not reload_active and _sample_speed<.15:
        action = "hit"
        hold = 0.31
        start(action,1.15,0.055,true)

func step(unit, speed: float, dt: float) -> void:
    if close_pose and unit.kit.fire:
        var state = unit.kit.fire
        lift = state.impulse*unit.kit.handling().rise*exp(-state.age*12.)
        var pitch := 0.
        if target_point.is_finite():
            var line: Vector3 = target_point-unit.position-Vector3.UP*1.35
            pitch = clampf(atan2(line.y,Vector2(line.x,line.z).length()),-.47,.47)
        elevation = lerpf(elevation,pitch,1.-exp(-dt*18.))
    var stance: int = unit.kit.posture
    var standing_gait := gait_state.gait(speed,unit.sprinting)
    var moving := speed>0.1
    var shot: bool = last_shot>=0 and unit.shots_fired!=last_shot
    last_shot = unit.shots_fired
    hold = maxf(0,hold-dt)
    if stance!=posture:
        hold = 0
        reload_active = false
        if posture>=0 and (stance==2 or posture==2):
            action = "down" if stance==2 else "up"
            var length := player.get_animation("ops/"+action).length
            var duration := length
            var seek := 0.
            if stance_windows and stance_windows.crouch_gate>0.:
                if stance==1:
                    duration=minf(length,stance_windows.crouch_gate)
                var previous := player.current_animation
                if previous in [&"ops/up",&"ops/down"] and feet.hips>=0:
                    # Match the current blended height when a player reverses
                    # mid-transition, not the beginning of the other clip.
                    var current_hip := rig.get_bone_pose_position(feet.hips).y
                    seek=minf(stance_windows.resume_at(stance!=2,current_hip),duration*.94)
                if feet.influence>0.:
                    feet.clear_contacts()
            hold = clampf((duration-seek)/StanceWindows.RATE,.16,.79) if duration<length or seek>0. else clampf(length/StanceWindows.RATE,.27,.79)
            if seek>0.:
                start(action,StanceWindows.RATE)
                player.seek(seek,false)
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
            start(action,StanceWindows.RATE)
        return
    if not moving:
        var aim: bool = unit.possessed or intent>.38 or unit.target!=null or unit.cooldown_left>0
        start(["aim" if aim else "ready","low","flat"][stance])
    else:
        var key := standing_gait if stance==0 else ("sneak" if stance==1 else "crawl")
        var pace: float = LOCOMOTION_PACE[key]
        stride = lerpf(stride,clampf(speed/pace,.43,1.6),1.-exp(-dt*17.))
        start_locomotion(key,stride,.16 if stance!=0 else .105)

func death(direction: Vector3, stance: int) -> String:
    falling = true
    feet.release()
    if stance!=0:
        return "ops/low_die" if stance==1 else "ops/flat_die"
    if direction.is_zero_approx():
        return "fall"
    if direction.z>absf(direction.x):
        return "ops/back"
    return "ops/right" if direction.x>absf(direction.z) else "ops/die"
