extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		errors+=1
		printerr(why)

func key(code: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=down
	event.echo=echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func right(field, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	event.pressed=down
	field.direct.handle(event)

func run() -> void:
	root.size = Vector2i(960,540)
	var field=FIELD.instantiate()
	field.map_size="small"
	field.map_seed=81210
	field.strategic_region_metadata=""
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.paused=false
	var unit: TacticalUnit
	for u: TacticalUnit in field.units:
		if u.team==0 and u.kind=="infantry" and u.deployed():
			unit=u
			break
	if not unit:
		printerr("No ordinary Quick Battle infantry for control assertions")
		field.free()
		quit(2)
		return
	field.hud.select_all(unit)
	# Match the regular Quick Battle handoff entry and hardware state.
	field.orders.toggle()
	check(field.orders.actor==unit and field.direct.captured,"First-person control must own the pointer.")
	key(KEY_W,true)
	key(KEY_E,true)
	field.direct.poll()
	check(unit.move_goal.distance_to(unit.position)>2. and field.direct.turn_axis()==-1.,
		"Fresh movement and outdoor turn presses are responsive.")
	var yaw: float=field.orders.yaw
	field.orders.camera_step(.1)
	check(field.orders.yaw<yaw,"Outdoor E still turns the first-person camera.")

	field.direct.focus(false)
	field.hud.refresh(1.)
	check(field.hud.control_badge.text.contains("INPUT RELEASED") and not field.direct.captured,
		"Focus release must not advertise live first-person input.")
	field.direct.focus(true)
	field.hud.refresh(1.)
	check(not field.hud.control_badge.text.contains("INPUT RELEASED") and field.direct.captured,
		"Focus regain must restore live direct-control feedback.")
	key(KEY_W,true,true)
	key(KEY_E,true,true)
	field.direct.poll()
	check(unit.move_goal==unit.position and field.direct.turn_axis()==0.,
		"Held keyboard repeats must not cross focus recapture.")
	key(KEY_W,false)
	key(KEY_E,false)
	key(KEY_W,true)
	key(KEY_Q,true)
	field.direct.poll()
	check(unit.move_goal.distance_to(unit.position)>2. and field.direct.turn_axis()==1.,
		"New physical presses work immediately after release.")
	field.paused=true
	field.direct.sync()
	field.paused=false
	field.direct.sync()
	key(KEY_W,true,true)
	key(KEY_Q,true,true)
	field.direct.poll()
	check(unit.move_goal==unit.position and field.direct.turn_axis()==0.,"Pause must reset held actions too.")
	key(KEY_W,false)
	key(KEY_Q,false)

	field.direct.preferences.set_value("controls","toggle_ads",true)
	right(field,true)
	right(field,true)
	check(field.direct.aiming,"Duplicate down events cannot toggle the same held button twice.")
	right(field,false)
	right(field,true)
	check(not field.direct.aiming,"A new press may toggle normally.")
	right(field,false)

	key(KEY_W,true)
	key(KEY_E,true)
	key(KEY_SHIFT,true)
	key(KEY_V,true)
	key(KEY_V,false)
	check(not field.orders.actor and unit.move_goal==unit.position,"V restores RTS and stops the former first-person intent.")
	check(Input.is_key_pressed(KEY_W) and Input.is_key_pressed(KEY_E)
		and not field.direct.allows_rts_camera_key(KEY_W)
		and not field.direct.allows_rts_camera_key(KEY_E)
		and not field.direct.allows_rts_camera_key(KEY_SHIFT),
		"A held FPS pan, turn and sprint key cannot be reused immediately by RTS.")
	key(KEY_W,true,true)
	check(not field.direct.allows_rts_camera_key(KEY_W),"Autorepeat does not reserve the key for RTS.")
	key(KEY_W,false)
	key(KEY_E,false)
	key(KEY_SHIFT,false)
	key(KEY_W,true)
	check(field.direct.allows_rts_camera_key(KEY_W) and Input.is_key_pressed(KEY_W),"Fresh RTS pan resumes after release.")
	key(KEY_W,false)
	var vehicles: Array = field.units.filter(func(u): return u.team==0 and u.kind=="vehicle" and u.deployed())
	check(not vehicles.is_empty(),"Normal Quick Battle needs a vehicle witness.")
	if not vehicles.is_empty():
		var tank = field.units.filter(func(u): return u.team==0 and u.kit.item=="main_battle_tank")
		# Some Quick Battle seeds deploy another vehicle family. Use the
		# production unit factory for a known crew-panel witness if needed.
		if tank.is_empty():
			field._spawn_unit(0,"vehicle",field.blue_spawn+Vector3.RIGHT*8.,"main_battle_tank")
			tank = [field.units.back()]
		var vehicle = tank[0]
		field.hud.select_all(vehicle)
		field._unhandled_input(_control_event(KEY_V))
		field.hud.refresh(1.)
		check(field.orders.actor==vehicle and field.hud.control_badge.get_parent().visible
			and field.hud.control_badge.text.contains("VEHICLE CONTROL"),"Vehicle possession lacked authoritative direct feedback.")
		await process_frame
		var hud = field.hud
		var badge: Control = hud.control_badge.get_parent()
		var crew: Control = hud.crew_panel.get_parent()
		check(hud.control_badge.get_minimum_size().x <= badge.size.x
			and hud.control_badge.get_minimum_size().y <= badge.size.y,
			"Control feedback should fit the compact label at 960x540.")
		check(crew.visible and not badge.get_global_rect().intersects(crew.get_global_rect()),
			"Vehicle ownership must not overlap the visible crew station UI.")
		field.orders.leave()
		field.hud.refresh(1.)
		check(not field.hud.control_badge.get_parent().visible,"RTS feedback must release the direct badge.")
	field.free()
	await process_frame
	print("Direct input ownership normal battle errors=",errors)
	quit(0 if errors==0 else 1)

func _control_event(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	return event