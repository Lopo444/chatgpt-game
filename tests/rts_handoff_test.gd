extends SceneTree
## Exercises the actual V-key handlers in standalone tactical play.
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func key_v(echo := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_V
	event.pressed = true
	event.echo = echo
	return event

func run() -> void:
	root.size = Vector2i(1280,720)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "small"
	root.add_child(field)
	field.set_physics_process(false)
	field.set_process(false)
	await process_frame

	var leader: TacticalUnit = field.units[0]
	field.hud.select_all(leader)
	field.orders.command(KEY_T)
	var squad: Array = field.selected.duplicate()
	check(squad.size() >= 4 and squad[0] == leader,"Selected the lead infantry squad")
	if squad.size() < 4:
		field.free()
		quit(1)
		return
	var squadmate: TacticalUnit = squad[1]
	var injured: TacticalUnit = squad[2]
	var destination := squadmate.position+Vector3(5,0,-4)
	squadmate.order_move([squadmate.position,destination],false)
	var route := squadmate.path.duplicate()

	field.camera_position = field.blue_spawn + Vector3(12,54,18)
	field.camera_pitch = -.98
	field.camera_yaw = .49
	field._update_camera()
	field.camera.fov = 53.
	var original: Transform3D = field.camera.global_transform
	var original_position: Vector3 = field.camera_position
	field.direct.focused = true
	field._unhandled_input(key_v())
	check(field.orders.actor == leader and field.orders.first_person,"V takes over the first selected unit")
	check(field.selected == [leader],"Direct control only targets the possessed unit")
	check(squadmate.path == route,"Taking over does not cancel squadmates' orders")
	field.direct.handle(key_v(true))
	check(field.orders.actor == leader,"Holding V does not immediately leave")
	field.orders.look(Vector2(75,-25))
	field.orders.camera_step(0.)
	# Simulate changed backing camera state while the visible camera is possessed.
	field.camera_position += Vector3(5,4,3)
	field.camera_yaw = -1.2
	field.camera_pitch = -.55
	injured.medical.state = "down"
	check(field.direct.handle(key_v()),"The first-person input handler consumes V")
	var survivors := squad.filter(func(unit): return unit != injured)
	check(not field.orders.actor and not field.direct.captured and leader.visible,"Returning releases direct control")
	check(field.selected == survivors,"V restores the previous available selection in order")
	check(survivors.all(func(unit): return unit.selected) and not injured.selected,"Selection indicators match restored units")
	check(squadmate.path == route,"Returning leaves squadmates' routes intact")
	check(field.camera.global_transform.is_equal_approx(original) and is_equal_approx(field.camera.fov,53.),"Returns to the original camera and FOV")
	check(field.camera_position.is_equal_approx(original_position) and is_equal_approx(field.camera_yaw,.49) and is_equal_approx(field.camera_pitch,-.98),"Restores command-camera controls too")
	field.hud.refresh(1.)
	check(field.hud.feedback.text.begins_with("RTS control"),"Command HUD confirms return")
	await process_frame

	# Go in again and check the forced handoff when the controlled unit dies.
	field._unhandled_input(key_v())
	check(field.orders.actor == leader,"Restored lead unit can be controlled again")
	leader.take_hit(leader.hp,Vector3.ZERO,false,false)
	check(not field.orders.actor and field.selected == survivors.slice(1),"Losing the controlled unit restores surviving squadmates")
	check(field.selected.all(func(unit): return unit.selected and unit.deployed()),"Only available units remain selected")
	check(field.camera.global_transform.is_equal_approx(original),"Forced handoff restores the same view")
	# Closing an active field must also release its pointer and transient state.
	field._unhandled_input(key_v())
	check(field.orders.actor == squadmate,"The surviving squadmate is ready to control")
	var pointer = field.direct
	field.free()
	check(not pointer.captured,"Closing the scene releases the pointer")
	if not failed:
		print("RTS/first-person handoff passed.")
	quit(int(failed))
