extends "res://tests/live_grade_c_cottage_test.gd"

func exercise(field, _source: Dictionary) -> void:
	for i in 4:
		await physics_frame
	var trial=field.live_cottage
	check(is_instance_valid(trial) and is_instance_valid(trial.fitted_leaf),"The real campaign cottage must bind its door.")
	if not trial or not trial.fitted_leaf:
		return
	for member: TacticalUnit in field.units:
		if member.team==0 and member.kind=="infantry" and member.deployed():
			actor=member
			break
	check(is_instance_valid(actor),"The generated campaign field must have friendly infantry.")
	if not actor:
		return
	var entry: Vector3=trial.stock.to_global(Vector3(0.,0.,LIVE.LOT.z*.5+1.65))
	entry.y=field.terrain_height_at(entry)+.08
	actor.global_position=entry
	field.hud.select_all(actor)
	toggle(field)
	field.paused=false
	field.direct.focus(true)
	check(field.orders.actor==actor and trial.mobility(actor),"Use real direct input near the live door.")
	var before: float=field.orders.yaw
	var was_open: bool=trial.fitted_leaf.is_open
	var key:=InputEventKey.new()
	key.keycode=KEY_E
	key.pressed=true
	# Set the actual global hardware state as well; old camera_step leaked this E.
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	field.direct.handle(key)
	check(Input.is_key_pressed(KEY_E) and trial.pending_door_actor==actor and field.direct.turn_axis()==0.,
		"The genuine fitted door claims the same E press without a turn.")
	field.orders.camera_step(.22)
	check(is_equal_approx(field.orders.yaw,before),"Actual held door key never changes camera yaw.")
	await physics_frame
	trial.mobility(actor)
	await physics_frame
	check(trial.fitted_leaf.is_open!=was_open,"Existing door interaction still toggles normally.")
	key.echo=true
	field.direct.handle(key)
	check(trial.pending_door_actor==null and field.direct.turn_axis()==0.,"Repeat cannot queue a second door action or start turning.")
	var release := InputEventKey.new()
	release.keycode=KEY_E
	release.pressed=false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	field.direct.handle(release)
	field.orders.leave()
	print("Direct input contextual cottage ownership verified.")
