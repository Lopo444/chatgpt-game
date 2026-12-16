extends SceneTree
var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280,720)
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.map_size = "large"
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	f.paused = true
	f.hud.refresh(1.0)
	var n: int = f.units.size()
	f.hud.buttons.keys()[0].pressed.emit()
	check(f.units.size()==n and f.objectives.command_points[0]==85 and not f.purchase("Armor","Single vehicle"),"queued purchase")
	f._physics_process(10)
	check(f.eta==3,"pause")
	f.paused = false
	f._physics_process(0.1)
	check(f.units.size()==n,"early arrival")
	f._deliver(3)
	check(f.units.size()==n+1,"delayed arrival")
	var start := Time.get_ticks_usec()
	for i in 100:
		f.hud.select_all()
		f.hud.refresh(0.11)
	print("100 select and HUD updates us ",Time.get_ticks_usec()-start)
	f.hud.select_all(f.units[0])
	var point: Vector3 = f._ground_at(Vector2(640,360))
	check(point.is_finite() and absf(point.y-f.terrain_height_at(point))<0.01,"terrain projection")
	f.camera_position.x = 115
	f._update_camera()
	f._order_units(Vector2(640,360))
	check(f.units[0].move_goal.x>100,"large map")
	var index := -1
	for i in f.obstacles.size():
		if f.obstacles[i].has("garrison") and f.enter_building(i,0):
			index = i
			break
	check(index>=0,"route")
	var u = f.units[0]
	var item: Dictionary = f.obstacles[index]
	check(not u.path.is_empty(),"entrance order")
	# Start outside the entry trigger and exercise actual fixed-frame movement.
	var approach: Vector3 = f.doorway_point(item,u.doorway)
	var outward: Vector3 = (approach-item.position).normalized()
	u.position = approach+outward*6
	u.position.y = f.terrain_height_at(u.position)+0.1
	f.release_slot(0)
	start = Time.get_ticks_usec()
	check(f.enter_building(index,0),"entry command")
	print("Entry order us ",Time.get_ticks_usec()-start)
	var frames := 0
	while not u.seated and frames<200:
		await physics_frame
		u.tick(1.0/60.0,[u],f.navigation.grids.infantry,f.obstacles,f.battlefield_half,f)
		f._check_entry(u)
		frames += 1
	print("Approach physics frames ",frames)
	check(u.seated and u.collision_layer==0,"occupied")
	f.evacuate()
	check(not u.seated and item.garrison.occupants.is_empty() and u.collision_layer==2,"exit")
	f.enter_building(index,0)
	f._check_entry(u)
	f.damage_structure(index,100)
	check(not u.seated and item.destroyed and u.shelter<0,"collapse")
	f.campaign = {"test":true}
	f.time_elapsed = 181
	f.field_control = true
	f._physics_process(0.016)
	check(not f.ended and not f.purchase("Infantry","Soldier"),"long campaign and inventory lock")
	f.free()
	if not failed:
		print("Field play tests passed.")
	quit(int(failed))
