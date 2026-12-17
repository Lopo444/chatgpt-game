extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func capture(label: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "res://tools/reports/"+label+str(img.get_width())
	img.save_png(path+".png")
	img.resize(800,450,Image.INTERPOLATE_LANCZOS)
	img.save_png(path+"-small.png")

func run() -> void:
	root.borderless = true
	root.size = Vector2i(2560,1440) if "large" in OS.get_cmdline_user_args() else Vector2i(1920,1080)
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.map_size = "huge"
	root.add_child(f)
	f.hud.select_all(f.units[0])
	f.orders.command(KEY_T)
	f.orders.command(KEY_C)
	await capture("squad")
	f.orders.toggle()
	await capture("direct")
	f.orders.leave()
	f.hud.select_all(f.units[0])
	f.camera_position = Vector3(0,65,49)
	f._update_camera()
	for i in f.units.size():
		var u = f.units[i]
		var offset := Vector3((i/2%12-5.5)*6,0,(9+floori(i/24.0)*6)*(1 if u.team==0 else -1))
		offset.y = f.terrain_height_at(offset)+0.1
		u.position = offset
		u.move_goal = offset
	f.purchase("Armor","Dragoon")
	f.paused = false
	await capture("contact")
	var times := []
	var start := Time.get_ticks_usec()
	var prev := start
	while Time.get_ticks_usec()-start<15000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(now-prev)
		prev = now
	times.sort()
	var alive := 0
	var fired := 0
	for unit in f.units:
		alive += int(unit.alive)
		var rule: Dictionary = unit.kit.rule()
		fired += int(rule.mag+rule.reserve-unit.kit.rounds()[0]-unit.kit.rounds()[1])
	print("frames=",times.size()," mean_us=",(prev-start)/float(times.size())," p95_us=",times[floori(times.size()*0.95)]," alive=",alive," shots=",fired," elapsed=",f.time_elapsed)
	print("orders_us=",f.tactics.elapsed_us," navigation_us=",f.tactics.navigation_us," visual_update_us=",f.animation_us," static=",OS.get_static_memory_usage()," textures=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	await capture("combined")
	f.paused = true
	var vehicle = f.units.back()
	f.hud.select_all(vehicle)
	f.camera_position = vehicle.position+Vector3(0,20,16)
	f._update_camera()
	await capture("vehicle")
	for i in f.obstacles.size():
		if not f.obstacles[i].has("garrison"):
			continue
		for j in f.units.size():
			var unit = f.units[j]
			if unit.team==0 and unit.kind=="infantry" and unit.alive and f.enter_building(i,j):
				unit.position = f.doorway_point(f.obstacles[i],unit.doorway)
				f._check_entry(unit)
				f.hud.select_all(unit)
				f.camera_position = unit.position+Vector3(0,23,20)
				f._update_camera()
				await capture("building")
				break
		if not f.obstacles[i].garrison.occupants.is_empty():
			break
	f.free()
	quit()
