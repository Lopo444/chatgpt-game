extends RefCounted
## Input adapter. Possession does not own a second actor or fire loop.
var field
var actor: TacticalUnit
var old_camera: Transform3D
var yaw := 0.0
var follow := false
var spacing := 1.0

func _init(owner) -> void:
	field = owner

func leave() -> void:
	if not actor:
		return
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
	if not unit.deployed() or unit.kind!="infantry" or unit.shelter>=0:
		field.feedback = "Select infantry outside a building"
		return
	field.hud.select_all(unit)
	field.hud.stop_units()
	field.boarding = false
	field.middle_drag = false
	field.selecting = false
	field.selection_box.hide()
	old_camera = field.camera.global_transform
	yaw = field.camera_yaw
	actor = unit
	actor.possessed = true
	field.feedback = "WASD move / Q E turn / click enemy / K follow / V RTS"
	camera_step(0)

func camera_step(dt: float) -> void:
	yaw += (int(Input.is_key_pressed(KEY_Q))-int(Input.is_key_pressed(KEY_E)))*dt*1.8
	var back := Vector3.BACK.rotated(Vector3.UP,yaw)
	var p := actor.position+back*5.5+Vector3.UP*3.6
	p.y = maxf(p.y,field.terrain_height_at(p)+1.5)
	field.camera.global_position = p
	field.camera.look_at(actor.position-back*7+Vector3.UP*1.1)

func drive(axis: Vector2, cursor: Vector2, firing: bool) -> void:
	var delta := Vector3(axis.x,0,axis.y).limit_length().rotated(Vector3.UP,yaw)
	actor.move_goal = actor.position+delta*4
	actor.target = null
	actor.trigger = firing
	var best := 38.0
	for enemy in field.units:
		if not enemy.deployed() or enemy.team==actor.team or field.camera.is_position_behind(enemy.position):
			continue
		var d: float = field.camera.unproject_position(enemy.position+Vector3.UP).distance_to(cursor)
		if d<best:
			best = d
			actor.target = enemy if firing else null
	var aim: Vector3 = field.camera.project_ray_normal(cursor)
	if actor.presentation:
		actor.presentation.rotation.y = atan2(-aim.x,-aim.z)

func poll() -> void:
	var axis := Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var view: Viewport = field.get_viewport()
	drive(axis,view.get_mouse_position(),Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and view.gui_get_hovered_control()==null)

func command(key: Key) -> void:
	if key==KEY_V:
		toggle()
		return
	if field.selected.is_empty():
		return
	var first: TacticalUnit = field.selected[0]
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
		if key==KEY_R:
			u.kit.reload_weapon()
		if u.kind!="infantry":
			continue
		match key:
			KEY_C: u.set_posture((u.kit.posture+1)%3)
			KEY_J: u.kit.detached = not u.kit.detached
			KEY_L: u.kit.walking = not u.kit.walking
			KEY_Y:
				if u.kit.cycle():
					u.apply_weapon()
			KEY_U:
				u.kit.squad = first.kit.squad
				u.kit.detached = false
