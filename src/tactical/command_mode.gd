extends RefCounted
## Input adapter. Possession does not own a second actor or fire loop.
var field
var actor: TacticalUnit
var old_camera: Transform3D
var first_person := false
const WeaponView = preload("res://src/tactical/weapon_view.gd")
const ArmView = preload("res://src/tactical/arm_view.gd")
var view
var normal_fov := 57.
var eye_height := 1.65
var pitch := 0.0
var yaw := 0.0
var follow := false
var spacing := 1.0

func _init(owner) -> void:
	field = owner

func leave() -> void:
	if not actor:
		return
	if is_instance_valid(view):
		view.hide()
		view.queue_free()
		view = null
	if actor.kit.vehicle:
		actor.kit.vehicle.reverse = false
		actor.kit.vehicle.braking = false
	if actor.kit.fire:
		actor.kit.fire.aiming = false
		actor.kit.fire.latched = false
	field.camera.fov = normal_fov
	actor.visible = actor.alive
	actor.aim_point = Vector3.INF
	first_person = false
	actor.possessed = false
	actor.trigger = false
	actor.target = null
	actor.move_goal = actor.position
	actor.velocity = Vector3.ZERO
	actor = null
	follow = false
	field.camera.global_transform = old_camera
	field.feedback = "RTS control"

func toggle() -> void:
	if actor:
		leave()
		return
	if field.selected.is_empty() or field.ended:
		return
	var unit: TacticalUnit = field.selected[0]
	if not unit.deployed() or (unit.kind!="infantry" and unit.kit.item!="main_battle_tank") or unit.shelter>=0:
		field.feedback = "Select a tank or infantry outside a building"
		return
	field.hud.select_all(unit)
	field.hud.stop_units()
	field.boarding = false
	field.middle_drag = false
	field.selecting = false
	field.selection_box.hide()
	old_camera = field.camera.global_transform
	normal_fov = field.camera.fov
	eye_height = unit.kit.eye_height()
	yaw = unit.kit.vehicle.yaw if unit.kit.vehicle else field.camera_yaw
	actor = unit
	actor.pending_motion = 0.0
	actor.retry_motion = 0.0
	actor.possessed = true
	pitch = 0.0
	field.feedback = "RMB look / I view / LMB fire / K follow / V RTS"
	camera_step(0)

func camera_step(dt: float) -> void:
	yaw += (int(Input.is_key_pressed(KEY_Q))-int(Input.is_key_pressed(KEY_E)))*dt*1.8
	var back := Vector3.BACK.rotated(Vector3.UP,yaw)
	eye_height = move_toward(eye_height,actor.kit.eye_height(),dt*3.7)
	var eye: Vector3 = actor.position+Vector3.UP*eye_height
	var forward := (-back).rotated(Vector3.RIGHT.rotated(Vector3.UP,yaw),pitch)
	if actor.kit.vehicle:
		var vehicle = actor.kit.vehicle
		var head := Vector3(0.,3.6,.38)
		if actor.presentation and actor.presentation.turret:
			eye = actor.presentation.turret.global_position+Vector3.UP*(2.17 if vehicle.cover_open else 1.78)
		else:
			eye = actor.position+head
		if first_person:
			field.camera.global_position = eye
			field.camera.look_at(eye+forward*10.)
		else:
			var follow_pos := eye-forward*10.+Vector3.UP*2.
			follow_pos.y = maxf(follow_pos.y,field.terrain_height_at(follow_pos)+.6)
			field.camera.global_position = follow_pos
			field.camera.look_at(eye+forward*6.)
		return
	var p := eye
	if not first_person:
		var desired := eye-forward*5.5+Vector3.UP*1.95
		var query := PhysicsRayQueryParameters3D.create(eye,desired,1,[actor.get_rid()])
		var hit := actor.get_world_3d().direct_space_state.intersect_ray(query)
		p = desired if hit.is_empty() else hit.position+hit.normal*0.25
		p.y = maxf(p.y,field.terrain_height_at(p)+0.45)
	field.camera.global_position = p
	field.camera.look_at(eye+forward*7)
	if first_person and actor.presentation and actor.presentation.motion:
		if not is_instance_valid(view):
			view = ArmView.new() if ArmView.available() else WeaponView.new()
			field.camera.add_child(view)
			view.build(actor)
		view.show()
		view.update_pose(actor,0.0 if field.paused else dt)
		if view is ArmView:
			field.camera.fov = lerpf(normal_fov,view.aim_fov,smoothstep(0.,1.,view.ads))
			field.camera.rotate_object_local(Vector3.RIGHT,view.impulse*actor.kit.handling().rise*.25)
	if not (first_person and view is ArmView):
		var aim: bool = first_person and actor.kit.fire and actor.kit.fire.aiming and actor.kit.remaining<=0.
		field.camera.fov = lerpf(field.camera.fov,normal_fov*.79 if aim else normal_fov,1.-exp(-dt*15.)) if first_person else normal_fov
		if not first_person and is_instance_valid(view):
			view.hide()

func look(motion: Vector2) -> void:
	yaw -= motion.x*0.004
	pitch = clampf(pitch-motion.y*0.004,-0.85,0.85)

func drive(axis: Vector2, cursor: Vector2, firing: bool) -> void:
	var delta := Vector3(axis.x,0,axis.y).limit_length().rotated(Vector3.UP,yaw)
	if actor.kit.vehicle:
		var state = actor.kit.vehicle
		state.braking = axis.is_zero_approx() and absf(state.speed)>.01
		if state.braking:
			delta = Vector3.FORWARD.rotated(Vector3.UP,actor.kit.facing)
			state.reverse = state.speed<0.
			if state.reverse:
				delta = -delta
		else:
			state.reverse = axis.y>0.
	actor.move_goal = actor.position+delta*(14 if actor.kit.vehicle else 4)
	if not (actor.kit.fire and actor.kit.fire.burst>0):
		actor.target = null
	actor.trigger = firing
	actor.aim_point = field.camera.project_ray_origin(cursor)+field.camera.project_ray_normal(cursor)*actor.weapon_range
	if not firing:
		return
	var best := 38.0
	for enemy in field.units:
		if not enemy.deployed() or enemy.team==actor.team or not field.intel.observed(actor.team,enemy) or field.camera.is_position_behind(enemy.position):
			continue
		if actor.kit.fire and actor.global_position.distance_squared_to(enemy.global_position)>actor.weapon_range*actor.weapon_range:
			continue
		var d: float = field.camera.unproject_position(enemy.position+Vector3.UP).distance_to(cursor)
		if d<best:
			best = d
			actor.target = enemy if firing else null
	var aim: Vector3 = field.camera.project_ray_normal(cursor)
	if actor.presentation and not actor.kit.vehicle:
		actor.presentation.rotation.y = atan2(-aim.x,-aim.z)

func poll() -> void:
	var axis := Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var view: Viewport = field.get_viewport()
	var centered: bool = first_person and actor.kit.fire!=null
	if actor.kit.fire:
		actor.kit.fire.aiming = centered and Input.is_key_pressed(KEY_SHIFT)
	drive(axis,view.get_visible_rect().size*.5 if centered else view.get_mouse_position(),Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and view.gui_get_hovered_control()==null)

func command(key: Key) -> void:
	if key==KEY_I and actor:
		first_person = not first_person
		if actor.kit.fire and not first_person:
			actor.kit.fire.aiming = false
		actor.visible = actor.kind=="vehicle" or not first_person
		camera_step(0)
		return
	if key==KEY_V:
		toggle()
		return
	if field.selected.is_empty():
		return
	var first: TacticalUnit = field.selected[0]
	if first.kit.item=="main_battle_tank" and not field.ended:
		var state = first.kit.vehicle
		if key in [KEY_1,KEY_2,KEY_3,KEY_4]:
			field.feedback = field.Carriers.seat(field,first,key-KEY_1)
			return
		if key==KEY_N:
			field.feedback = field.Carriers.assign(field,first)
			return
		if key==KEY_O:
			field.feedback = "Dismounted %d / stop for exit" % field.Carriers.unload(field,first)
			return
		if key==KEY_L:
			state.cover_open = not state.cover_open
			field.feedback = "Hatch open / exposed" if state.cover_open else "Hatch secured"
			return
	if key==KEY_P and first.kind=="vehicle" and not field.ended:
		if first.velocity.length_squared()>0.01 or first.suppression>0.1:
			field.feedback = "Stop and wait for stress to fall"
		else:
			field.feedback = "Component repaired" if first.kit.repair() else "No fault or no spares"
		return
	if key in [KEY_N,KEY_O,KEY_M] and first.kit.spec.has("seats") and not field.ended:
		if key==KEY_N:
			field.feedback = "Boarded %d nearby" % field.Carriers.board(field,first)
		elif key==KEY_O:
			field.feedback = "Unloaded %d" % field.Carriers.unload(field,first)
		else:
			field.feedback = "Transferred %d rifle rounds" % field.Carriers.supply(field,first)
		return
	if key==KEY_T and not actor and first.kind=="infantry":
		var id: int = first.kit.squad
		field.selected.clear()
		for unit in field.units:
			var include: bool = unit.deployed() and unit.team==0 and unit.kind=="infantry" and unit.kit.squad==id and not unit.kit.detached
			unit.select(include)
			if include:
				field.selected.append(unit)
		return
	if key==KEY_K:
		follow = not follow
		field.feedback = "Squad follows" if follow else "Independent control"
		return
	if key==KEY_Z:
		spacing = 1.55 if spacing==1.0 else 1.0
		field.feedback = "Wide spacing" if spacing>1 else "Normal spacing"
		return
	for u in field.selected:
		if key==KEY_M and u.kit.fire:
			u.kit.fire.rotate(u.kit)
			u.kit.fire.latched = u.trigger
			field.feedback = "Selector  /  "+u.kit.fire.mode(u.kit).to_upper()
		if key==KEY_R:
			if u.kit.fire and u.kit.remaining>0:
				u.kit.remaining = 0.
			elif u.kit.reload_weapon() and u.kit.fire:
				field.effects.sound("release",u.position+Vector3.UP)
		if u.kind!="infantry":
			continue
		match key:
			KEY_C: u.set_posture((u.kit.posture+1)%3)
			KEY_J: u.kit.detached = not u.kit.detached
			KEY_L: u.kit.walking = not u.kit.walking
			KEY_Y:
				if u.kit.cycle():
					u.apply_weapon()
					u.kit.fire.latched = u.trigger
			KEY_U:
				u.kit.squad = first.kit.squad
				u.kit.detached = false
