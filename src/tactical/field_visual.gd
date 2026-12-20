extends Node3D
## Presentation only. The unit owns orders, time, hit rolls and collision.
static var colors: Dictionary = {}
static var bands := {}
var flash: MeshInstance3D
var turret: Node3D
var gun: Node3D
var muzzle: Node3D
var left: Node3D
var right: Node3D
const OperatorMotion = preload("res://src/tactical/operator_motion.gd")
var motion: OperatorMotion
var player: AnimationPlayer
var flag: MeshInstance3D
var recoil: Tween
var boarding: Tween
var was_idle := false
var treads: Array[StandardMaterial3D] = []
var tread_rate := 0.0
var hull: MeshInstance3D
var finish
var gear
const Continuity := preload("res://src/tactical/operator_stride_continuity.gd")
var pose_clock: Continuity
var phase := 0.0

func configure(scene: PackedScene, team: int) -> void:
    var model := scene.instantiate()
    add_child(model)
    turret = model.find_child("Turret", true, false)
    muzzle = model.find_child("Muzzle", true, false)
    left = model.find_child("LeftLeg", true, false)
    right = model.find_child("RightLeg", true, false)
    gun = model.find_child("Gun", true, false)
    if turret and scene.resource_path.get_file() in ["abrams.tscn","leopard.tscn"]:
        hull = model.find_child("Hull",true,false) as MeshInstance3D
        var abrams := scene.resource_path.ends_with("abrams.tscn")
        tread_rate = 1.25 if abrams else 1.44
        if hull:
            for index in ([8,9] if abrams else [3,4]):
                if index<hull.mesh.get_surface_count() and hull.get_active_material(index) is StandardMaterial3D:
                    var belt: StandardMaterial3D = hull.get_active_material(index).duplicate()
                    hull.set_surface_override_material(index,belt)
                    treads.append(belt)
    if turret and gun:
        gun.reparent(turret)
    if turret and muzzle:
        muzzle.reparent(gun if gun else turret)
    var mount := model.find_child("RoofMount",true,false)
    if turret and mount:
        mount.reparent(turret)
    if hull and get_parent() and get_parent().get("kit"):
        finish = preload("res://src/tactical/armor_finish.gd").new()
        finish.bind(self,scene.resource_path.get_file().get_basename())
    var unit = get_parent()
    if unit and unit.get("kit") and unit.kit.vehicle:
        var key := scene.resource_path.get_file().get_basename()
        if key=="dragoon":
            hull = model.find_child("Hull",true,false) as MeshInstance3D
        gear = preload("res://src/tactical/running_gear.gd").new()
        if hull:
            gear.bind(self,key)
    if team == 1:
        rotation.y = PI
    player = model.find_child("AnimationPlayer",true,false)
    if player:
        for clip in ["idle","walk","sprint"]:
            if player.has_animation(clip):
                player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
        connect_operator()
        play_motion("idle")
        if DisplayServer.get_name() != "headless":
            var screen := VisibleOnScreenNotifier3D.new()
            screen.aabb = AABB(Vector3(-1,-0.4,-1),Vector3(2,2.7,2))
            screen.screen_entered.connect(func(): player.active = true)
            screen.screen_exited.connect(func():
                player.active = false
                if pose_clock:
                    pose_clock.deactivate())
            add_child(screen)
            player.advance(0)
            player.active = false
    flag = MeshInstance3D.new()
    var large := turret!=null
    if not bands.has(large):
        var marker := CylinderMesh.new()
        marker.height = 0.045
        marker.radial_segments = 24
        marker.top_radius = 1.91 if large else 0.74
        marker.bottom_radius = marker.top_radius
        bands[large] = marker
    flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var band: CylinderMesh = bands[large]
    var paint := StandardMaterial3D.new()
    paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    paint.albedo_color = Color(0.09,0.54,1,0.48) if team == 0 else Color(1,0.18,0.09,0.48)
    flag.mesh = band
    if not colors.has(team):
        colors[team] = paint
    flag.material_override = colors[team]
    flag.position.y = 0.045
    add_child(flag)

func connect_operator() -> void:
    if player:
        var candidate = preload("res://src/tactical/operator_motion.gd").new()
        if candidate.bind(self):
            motion = candidate
            pose_clock=motion.gait_state
            player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func track_target(dt: float) -> void:
    var unit = get_parent()
    var kit = unit.kit
    if kit.jammed():
        return
    var goal: Vector3 = unit.aim_point if unit.possessed else Vector3.INF
    var contact = unit.target if is_instance_valid(unit.target) else unit.tracked
    if is_instance_valid(contact) and contact.deployed():
        goal = contact.global_position+Vector3.UP*1.5
    if not goal.is_finite():
        return
    var delta := goal-turret.global_position
    var desired := atan2(-delta.x,-delta.z)
    turret.global_rotation.y = rotate_toward(turret.global_rotation.y,desired,kit.family.traverse*dt)
    var offset := goal-gun.global_position
    var pitch := atan2(offset.y,Vector2(offset.x,offset.z).length())
    gun.rotation.x = move_toward(gun.rotation.x,clampf(pitch,kit.family.min_pitch,kit.family.max_pitch),kit.family.elevation*dt)

func advance(velocity: Vector3, dt: float) -> void:
    if motion:
        if not player.active:
            # An inactive mixer cannot render or solve a pose. Keep only its
            # existing teardown; do not query camera or measure a distance.
            if motion.detail_possible and motion.close_arm:
                motion.release_detail()
            if pose_clock.visible_last:
                pose_clock.deactivate()
            if motion.feet.influence>0.:
                motion.feet.release()
            return
        var camera := get_viewport().get_camera_3d()
        var distance := global_position.distance_squared_to(camera.global_position) if camera else 0.0
        motion.detail_step(get_parent(),distance,dt)
        var sample_time := pose_clock.budget(distance,dt,true)
        if sample_time>0.:
            if pose_clock.reentry:
                motion.resume_pose(get_parent())
            var speed := motion.face(self,get_parent(),velocity,sample_time)
            motion.close_pose = distance<=1600
            motion.foot_weight = 1.-smoothstep(14.,23.,sqrt(distance))
            if not motion.close_pose and motion.feet.influence>0.:
                motion.feet.release()
            motion.step(get_parent(),speed,sample_time)
            # The detailed mixer owns one procedural solve per sample.
            motion.sample(sample_time)
        return
    var moving := velocity.length_squared() > 0.01
    if gear:
        if finish:
            finish.refresh(self)
        gear.advance(self,velocity,dt)
        return
    if not moving and was_idle:
        return
    was_idle = not moving
    if moving:
        var heading := atan2(-velocity.x,-velocity.z)
        if turret:
            turret.rotation.y = move_toward(wrapf(turret.rotation.y + rotation.y - heading,-PI,PI),0,dt)
        rotation.y = heading
    if player and not motion:
        var running := velocity.length_squared()>10.0
        player.speed_scale = clampf(velocity.length()/(6.0 if running else 2.5),0.55,1.45) if moving else 1.0
        play_motion(("sprint" if running else "walk") if moving else "idle")
    if left and right:
        phase = fmod(phase + velocity.length() * dt * 4.0, TAU) if moving else 0.0
        left.rotation.x = 0.46 * sin(phase)
        right.rotation.x = -left.rotation.x

func board_from(offset: Vector3) -> void:
    # The original roster member is already aboard. Finish the last visible
    # step outside the armor without moving the collision body or cloning it.
    end_boarding()
    if offset.length()<2.35:
        return
    position = offset
    look_at(global_position-Vector3(offset.x,0,offset.z))
    get_parent().show()
    flag.hide()
    boarding = create_tween()
    boarding.tween_property(self,"position",offset.limit_length(maxf(2.3,offset.length()-1.45)),.46)
    boarding.tween_callback(func():
        if get_parent().carrier>0:
            get_parent().hide()
        position = Vector3.ZERO
        flag.show()
        boarding = null)

func end_boarding() -> void:
    if boarding:
        boarding.kill()
        boarding = null
        position = Vector3.ZERO
        flag.show()

func emerge(offset: Vector3) -> void:
    var model := get_child(0) as Node3D
    model.position = offset.limit_length(1.5)
    model.create_tween().tween_property(model,"position",Vector3.ZERO,0.38).set_trans(Tween.TRANS_SINE)

func shot_origin(destination: Vector3) -> Vector3:
    var handling: Dictionary = get_parent().kit.handling() if get_parent() and get_parent().get("kit") else {}
    var pivot := turret if turret else self
    var delta := destination - pivot.global_position
    var stabilized: bool = gear and gun and turret and get_parent().kit.vehicle.tracked and get_parent().kit.vehicle.active
    if stabilized:
        var state = get_parent().kit.vehicle
        turret.rotation.y = angle_difference(rotation.y,state.yaw)
        gun.global_basis = Basis(Vector3.UP,state.yaw)*Basis(Vector3.RIGHT,state.pitch)
    elif not motion and delta.x * delta.x + delta.z * delta.z > 0.0001:
        pivot.global_rotation = Vector3(0,atan2(-delta.x,-delta.z),0)
        if gun:
            var offset := destination - gun.global_position
            var horizontal := Vector2(offset.x,offset.z).length()
            gun.rotation.x = clampf(atan2(offset.y,horizontal),-0.15,0.35)
    var origin := muzzle.global_position if muzzle else global_position + Vector3.UP * 1.5
    if is_inside_tree() and muzzle and DisplayServer.get_name() != "headless" and not (motion and motion.close_arm):
        if not flash:
            flash = MeshInstance3D.new()
            var flare := SphereMesh.new()
            flare.radial_segments = 8
            flare.rings = 4
            flare.radius = handling.get("flash",0.27 if gun else 0.055)
            flare.height = flare.radius*3.7
            var glow := StandardMaterial3D.new()
            glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
            glow.albedo_color = Color(1.0,0.71,0.26)
            flare.material = glow
            flash.mesh = flare
            flash.rotation.x = PI/2
            flash.position.z = -flare.radius
            flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            muzzle.add_child(flash)
        flash.scale = Vector3.ONE * handling.get("flash",flash.mesh.radius)/flash.mesh.radius
        flash.position.z = handling.get("flash",.055) if motion else -flash.mesh.radius
        flash.show()
        flash.create_tween().tween_callback(flash.hide).set_delay(0.06)
    if is_inside_tree() and (gun or (player and not motion)):
        if recoil:
            recoil.kill()
        var part: Node3D = gun if gun else get_child(0)
        if not part.has_meta("rest"):
            part.set_meta("rest",part.position)
        var rest: Vector3 = part.get_meta("rest")
        recoil = create_tween()
        var travel := part.basis.z.normalized() if gun else Vector3.BACK
        recoil.tween_property(part,"position",rest+travel*float(handling.get("kick",.025)),.038).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        recoil.tween_property(part,"position",rest,1./float(handling.get("recover",5.5))).set_trans(Tween.TRANS_SINE)
    return origin

func play_motion(clip: String) -> void:
    if player.current_animation != clip and player.has_animation(clip):
        player.play(clip,0.13)

func can_fall() -> bool:
    return player != null and player.has_animation("fall")

func fall(direction := Vector3.ZERO, stance := 0) -> float:
    if motion:
        motion.release_detail()
    flag.hide()
    end_boarding()
    if not can_fall():
        return .65
    for child in get_children():
        if child is VisibleOnScreenNotifier3D:
            child.queue_free()
    player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    player.active = true
    player.speed_scale = 1.
    var clip: String = motion.death(global_basis.inverse()*direction,stance) if motion else "fall"
    player.play(clip,0.)
    player.advance(0.)
    return maxf(.01,player.current_animation_length-.001)
