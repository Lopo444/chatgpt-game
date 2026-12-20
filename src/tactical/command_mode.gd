extends RefCounted
## Input adapter. Possession does not own a second actor or fire loop.
var field
var actor: TacticalUnit
var old_camera: Transform3D
var old_camera_position: Vector3
var old_camera_angles: Vector2
var rts_selection: Array = []
var _parked_move := {}
var first_person := false
const WeaponView = preload("res://src/tactical/weapon_view.gd")
const ArmView = preload("res://src/tactical/arm_view.gd")
var view
var movement_label: Label
var staged_view: Node3D
var opening_view_prepared := false
var staged_id := -1
var staged_slot := -1
var staged_configuration := ""
var normal_fov := 57.
var eye_height := 1.65
var eye_velocity := 0.0
const EYE_RESPONSE := 11.0
var pitch := 0.0
var yaw := 0.0
var follow := false
var spacing := 1.0
var formation_mode := 0

func _init(owner) -> void:
	field = owner

# Prepare just one likely opening view during foreground field entry, not in
# the input handler. Other units and portable assets still build on demand.
func stage_opening_view() -> void:
	if DisplayServer.get_name()=="headless" or actor or opening_view_prepared or (not field.campaign.is_empty() and not field.field_control):
		return
	for unit in field.units:
		if unit.team!=0 or unit.kind!="infantry" or not unit.deployed() or unit.shelter>=0:
			continue
		opening_view_prepared = true
		staged_view = build_view(unit)
		staged_id = unit.tactical_id
		staged_slot = unit.kit.slot
		staged_configuration = unit.kit.package.configuration
		break

func clear_staged_view() -> void:
	if is_instance_valid(staged_view):
		staged_view.queue_free()
		staged_view = null

func build_view(unit) -> Node3D:
	var next: Node3D = ArmView.new() if unit.presentation and unit.presentation.motion and ArmView.available() else WeaponView.new()
	next.hide()
	field.camera.add_child(next)
	next.build(unit)
	return next

func take_view() -> Node3D:
	if is_instance_valid(staged_view) and actor.tactical_id==staged_id and actor.kit.slot==staged_slot and actor.kit.package.configuration==staged_configuration:
		var next := staged_view
		staged_view = null
		if next is WeaponView:
			next.previous = actor.shots_fired
		return next
	clear_staged_view()
	return build_view(actor)

func install_movement_label() -> void:
	if not first_person or "--fp-movement-readout" not in OS.get_cmdline_user_args():
		return
	movement_label=preload("res://src/tactical/fp_movement_label.gd").new()
	movement_label.owner_field=field
	movement_label.unit=actor
	field.hud.add_child(movement_label)

# A camera peek is not an explicit Stop. Suspend only an already accepted
# plain player move, never attack, garrison, aid, or autonomous path work.
func park_plain_move(unit: TacticalUnit) -> void:
	_parked_move.clear()
	if unit.team!=0 or unit.task!="Advance" or unit.attack_move or unit.target or not unit.auto_route.is_empty() \
			or not unit.intent.is_finite() or unit.path_index>=unit.path.size():
		return
	_parked_move = {"id":unit.tactical_id,"serial":unit.movement_serial,
		"position":unit.position,"revision":field.navigation.revision,"intent":unit.intent,
		"autonomy":unit.autonomy,"path":unit.path.slice(unit.path_index)}
	field.release_route_reservation(unit.tactical_id)

func parked_move_for(unit: TacticalUnit) -> Dictionary:
	if _parked_move.is_empty() or unit!=actor or unit.tactical_id!=_parked_move.id or not unit.deployed() \
			or unit.shelter>=0 or unit.seated or field.ended or field.operation.retreat[0] \
			or unit.movement_serial!=_parked_move.serial or field.navigation.revision!=_parked_move.revision:
		return {}
	var origin: Vector3 = _parked_move.position
	var offset := unit.position-origin
	if Vector2(offset.x,offset.z).length_squared()>.01 or field.navigation.to_cell(origin)!=field.navigation.to_cell(unit.position):
		return {}
	return _parked_move

func cancel_parked_move(unit: TacticalUnit) -> void:
	if actor==unit:
		_parked_move.clear()

func leave(play_cue := false) -> void:
	if is_instance_valid(movement_label):
		movement_label.hide()
		movement_label.queue_free()
		movement_label=null
	if not actor:
		_parked_move.clear()
		return
	if field.live_cottage:
		field.live_cottage.leave(actor)
	field.direct.protect_rts_handoff()
	field.direct.clear_input()
	field.direct.tool = ""
	field.direct.message = ""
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
	actor.direct_run_weight = 0.
	actor.trigger = false
	actor.target = null
	actor.move_goal = actor.position
	actor.velocity = Vector3.ZERO
	var resume := parked_move_for(actor)
	_parked_move = {}
	if not resume.is_empty():
		# Same command, current booking window. Do not issue it a second time
		# or restore the consumed portion of the old waypoint list.
		actor.path = field.navigation.reserve_route(actor.tactical_id,resume.path,actor.speed,field.time_elapsed)
		actor.path_index = 0
		actor.intent = resume.intent
		actor.move_goal = actor.path.back()
		actor.task = "Advance"
		actor.autonomy = resume.autonomy
	actor = null
	field.direct.sync()
	follow = false
	field.camera_position = old_camera_position
	field.camera_pitch = old_camera_angles.x
	field.camera_yaw = old_camera_angles.y
	field.camera.global_transform = old_camera
	field.hud.select_group(rts_selection)
	rts_selection.clear()
	field.feedback = "RTS control / prior move resumed" if not resume.is_empty() else "RTS control / %d selected" % field.selected.size()
	if play_cue:
		field.play_control_cue()

func toggle() -> void:
	if actor:
		leave(true)
		return
	if field.selected.is_empty() or field.ended:
		return
	var unit: TacticalUnit = field.selected[0]
	if not unit.deployed() or (unit.kind!="infantry" and not unit.kit.vehicle) or unit.shelter>=0:
		field.feedback = "Select armor or infantry outside a building"
		return
	rts_selection = field.selected.duplicate()
	park_plain_move(unit)
	field.hud.select_all(unit)
	field.hud.stop_units()
	field.boarding = false
	field.middle_drag = false
	field.selecting = false
	field.selection_box.hide()
	old_camera = field.camera.global_transform
	old_camera_position = field.camera_position
	old_camera_angles = Vector2(field.camera_pitch,field.camera_yaw)
	normal_fov = field.camera.fov
	eye_height = unit.kit.eye_height()
	eye_velocity = 0.0
	yaw = unit.kit.vehicle.yaw if unit.kit.vehicle else field.camera_yaw
	actor = unit
	first_person = actor.kind=="infantry"
	install_movement_label()
	actor.visible = not first_person
	# Entering the view is not a request to advance the campaign clock.
	field.direct.sync()
	actor.pending_motion = 0.0
	actor.retry_motion = 0.0
	actor.possessed = true
	actor.direct_run_weight = 0.
	pitch = 0.0
	field.feedback = ("Direct control staged / Space resume" if field.paused
		else "Direct control / V RTS / Space pause")
	camera_step(0)
	field.play_control_cue()

# Closed-form critically damped eye offset. Carries velocity across stance
# reversals, with the same path at any frame rate for a fixed target.
func step_eye_height(target: float, dt: float) -> void:
	if dt<=0.:
		return
	var offset := eye_height-target
	var slope := eye_velocity+EYE_RESPONSE*offset
	var decay := exp(-EYE_RESPONSE*dt)
	var next_offset := (offset+slope*dt)*decay
	var next_velocity := (eye_velocity-EYE_RESPONSE*slope*dt)*decay
	if offset*next_offset<0. or (absf(next_offset)<.001 and absf(next_velocity)<.015):
		eye_height=target
		eye_velocity=0.
		return
	eye_height=target+next_offset
	eye_velocity=next_velocity

func camera_step(dt: float) -> void:
	yaw += field.direct.turn_axis()*dt*1.8
	var back := Vector3.BACK.rotated(Vector3.UP,yaw)
	step_eye_height(actor.kit.eye_height(),dt)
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
	field.camera.global_position = eye
	field.camera.look_at(eye+forward*7)
	if first_person:
		if not is_instance_valid(view):
			view = take_view()
		view.visible = field.direct.tool==""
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
	var prefs: ConfigFile = field.direct.preferences
	var speed := .004*clampf(float(prefs.get_value("controls","sensitivity",1.)),.1,3.)
	yaw -= motion.x*speed
	var vertical := -1. if prefs.get_value("controls","invert",false) else 1.
	pitch = clampf(pitch-motion.y*speed*vertical,-1.4,1.4)

func drive(axis: Vector2, cursor: Vector2, firing: bool) -> void:
	if not axis.is_zero_approx():
		_parked_move.clear()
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
	field.direct.poll()
	if not _parked_move.is_empty() and (not actor or parked_move_for(actor).is_empty()):
		_parked_move.clear()

func command(key: Key) -> void:
	if actor and actor.kit.fire:
		if key>=KEY_1 and key<=KEY_9:
			field.direct.select_slot(key-KEY_1+1)
			return
		if key in [KEY_CTRL,KEY_Z]:
			var posture := 1 if key==KEY_CTRL else 2
			actor.set_posture(0 if actor.kit.posture==posture else posture)
			return
		if key==KEY_Y:
			field.direct.select_slot(1+(actor.kit.slot+1)%actor.kit.spec.arms.size())
			return
		if key==KEY_I or (field.direct.tool!="" and key in [KEY_M,KEY_R]):
			return
	if key==KEY_I and actor:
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
