extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	if DisplayServer.get_name()!="headless":
		printerr("Use headless mode for this diagnostic.")
		quit(2)
		return
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size="small"
	field.map_seed=442218
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	var initial: int = field.units.size()
	for i in 384:
		field._spawn_unit(0,"infantry",field.blue_spawn)
		var actor: TacticalUnit = field.units[-1]
		actor.take_hit(actor.hp,Vector3.ZERO,false,false)
	if field.units.size()!=initial+384 or field.active_roster_size()!=initial:
		printerr("Churn fixture failed to build an equivalent live roster.")
		quit(1)
		return
	field.paused=false
	var durations := PackedFloat64Array()
	for i in 270:
		await physics_frame
		var before := Time.get_ticks_usec()
		field._step_field(1./60.)
		if i>=45:
			durations.append((Time.get_ticks_usec()-before)*.001)
	if field.field_step!=270:
		printerr("Expected exactly 270 actual simulation steps")
		quit(1)
		return
	durations.sort()
	var snapshot := []
	for actor in field.units:
		if actor.alive:
			snapshot.append([actor.tactical_id,actor.position,actor.hp,actor.path_index,actor.kit.squad])
	print("ORDERED_CHURN live=",field.active_roster_size()," total=",field.units.size()," ticks=",field.field_step,
		" median_ms=",durations[floori(durations.size()*.5)]," p95_ms=",durations[floori(durations.size()*.95)],
		" fingerprint=",hash(snapshot))
	field.free()
	quit()
