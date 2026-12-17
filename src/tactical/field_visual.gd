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
var was_idle := false
var treads: Array[StandardMaterial3D] = []
var tread_rate := 0.0
var hull: MeshInstance3D
var previous_speed := 0.0
var sample_time := 0.0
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
            screen.screen_exited.connect(func(): player.active = false)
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

func advance(velocity: Vector3, dt: float) -> void:
    if motion:
        var camera := get_viewport().get_camera_3d()
        var distance := global_position.distance_squared_to(camera.global_position) if camera else 0.0
        var interval := 0.125 if distance>14400 else (0.05 if distance>2500 else 0.0)
        sample_time += dt
        if player.active and sample_time>=interval:
            motion.step(get_parent(),velocity.length(),sample_time)
            if interval>0:
                player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
                player.advance(sample_time)
            else:
                player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
            sample_time = 0.0
        elif not player.active:
            sample_time = 0.0
    var moving := velocity.length_squared() > 0.01
    if hull and (moving or previous_speed>0 or absf(hull.rotation.x)>0.0001):
        var speed := velocity.length()
        var travel := velocity.dot(-global_basis.z)*dt*tread_rate
        for belt in treads:
            belt.uv1_offset.y = fposmod(belt.uv1_offset.y+travel,1.0)
        var pitch := clampf((previous_speed-speed)*0.006,-0.024,0.024)
        hull.rotation.x = lerpf(hull.rotation.x,pitch,1.0-exp(-dt*10))
        previous_speed = speed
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

func emerge(offset: Vector3) -> void:
    var model := get_child(0) as Node3D
    model.position = offset.limit_length(1.5)
    model.create_tween().tween_property(model,"position",Vector3.ZERO,0.38).set_trans(Tween.TRANS_SINE)

func shot_origin(destination: Vector3) -> Vector3:
    var pivot := turret if turret else self
    var delta := destination - pivot.global_position
    if delta.x * delta.x + delta.z * delta.z > 0.0001:
        pivot.global_rotation.y = atan2(-delta.x,-delta.z)
        if gun:
            var offset := destination - gun.global_position
            var horizontal := Vector2(offset.x,offset.z).length()
            gun.rotation.x = clampf(atan2(offset.y,horizontal),-0.15,0.35)
    var origin := muzzle.global_position if muzzle else global_position + Vector3.UP * 1.5
    if is_inside_tree() and muzzle and DisplayServer.get_name() != "headless":
        if not flash:
            flash = MeshInstance3D.new()
            var flare := SphereMesh.new()
            flare.radial_segments = 8
            flare.rings = 4
            flare.radius = 0.27 if gun else 0.055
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
        flash.show()
        flash.create_tween().tween_callback(flash.hide).set_delay(0.06)
    if is_inside_tree() and (gun or player):
        if recoil:
            recoil.kill()
        var part: Node3D = gun if gun else get_child(0)
        if not part.has_meta("rest"):
            part.set_meta("rest",part.position)
        var rest: Vector3 = part.get_meta("rest")
        recoil = create_tween()
        recoil.tween_property(part,"position",rest + Vector3.BACK * (0.13 if gun else 0.025),0.045)
        recoil.tween_property(part,"position",rest,0.18)
    return origin

func play_motion(clip: String) -> void:
    if player.current_animation != clip and player.has_animation(clip):
        player.play(clip,0.13)

func can_fall() -> bool:
    return player != null and player.has_animation("fall")

func fall(direction := Vector3.ZERO, stance := 0) -> void:
    flag.hide()
    player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
    player.active = true
    player.speed_scale = 1.0
    play_motion(motion.death(global_basis.inverse()*direction,stance) if motion else "fall")
    var cleanup := create_tween()
    cleanup.tween_interval(6.0)
    cleanup.tween_property(self,"position:y",position.y - 0.6,1.0)
    cleanup.tween_callback(queue_free)
