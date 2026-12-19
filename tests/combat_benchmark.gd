extends SceneTree
var scenario := ""
var quick := false

func _initialize() -> void:
	run.call_deferred()

func capture(label: String) -> void:
	if quick:
		await RenderingServer.frame_post_draw
		return
	for i in 5:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "res://tools/reports/"+scenario+label+str(img.get_width())
	img.save_png(path+".png")
	img.resize(800,450,Image.INTERPOLATE_LANCZOS)
	img.save_png(path+"-small.png")

func run() -> void:
	root.borderless = true
	root.size = Vector2i(2560,1440) if "large" in OS.get_cmdline_user_args() else Vector2i(1920,1080)
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.map_size = "huge"
	var args := OS.get_cmdline_user_args()
	if "sector" in args:
		f.map_size = "sector"
	quick = "fast" in args
	var actors := 300 if "infantry" in args else (150 if "armor" in args or "mixed" in args else 72)
	if "stress" in args:
		actors = 500
		f.unit_limit = actors+1
	var seconds := 60 if "extended" in args else 15
	if actors>72:
		scenario = "mass"+str(actors)
		if "legacy" in args:
			f.clear_routes = false
	if "dense" in args:
		scenario = "dense"
		f.strategic_region_metadata = "res://tests/urban_region.json"
	root.add_child(f)
	for i in range(f.units.size(),actors):
		f._spawn_unit(i%2,"infantry" if actors>=300 or ("mixed" in args and i%6<4) else "vehicle",Vector3.ZERO)
	f.profile = true
	for u in f.units:
		u.profile = true
	var selection := Time.get_ticks_usec()
	for i in 50:
		f.hud.select_all(f.units[i])
	print("50 selections us=",Time.get_ticks_usec()-selection)
	if f.units.size()!=actors:
		push_error("Scenario population mismatch")
		quit(1)
		return
	print("actors=",f.units.size()," buildings=",f.obstacles.filter(func(o):return o.has("garrison")).size())
	f.hud.select_all(f.units[0])
	f.orders.command(KEY_T)
	f.orders.command(KEY_C)
	await capture("squad")
	f.orders.toggle()
	await capture("direct")
	f.orders.command(KEY_I)
	await capture("eye")
	f.orders.command(KEY_I)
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
	var physics_samples := 0.0
	var process_samples := 0.0
	var setup := 0.0
	var calls := 0.0
	var mem := OS.get_static_memory_usage()
	var initial: float = f.time_elapsed
	var start := Time.get_ticks_usec()
	var prev := start
	var worst := 0
	var spike_at := 0.
	var slow := 0
	var peak := mem
	while (f.time_elapsed-initial<180 and not f.ended) if "endurance" in args else Time.get_ticks_usec()-start<seconds*1000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		physics_samples += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		process_samples += Performance.get_monitor(Performance.TIME_PROCESS)
		setup += RenderingServer.get_frame_setup_time_cpu()
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		if "dense" in args and times.size()==100:
			for i in f.obstacles.size():
				if f.obstacles[i].has("garrison"):
					f.damage_structure(i,100)
					break
		if now-prev>worst:
			worst = now-prev
			spike_at = (now-start)*.000001
		if now-prev>1000000./24.:
			slow += 1
		peak = maxi(peak,OS.get_static_memory_usage())
		times.append(now-prev)
		prev = now
	times.sort()
	var alive := 0
	var fired := 0
	var scan := 0
	var los := 0
	var motion := 0
	var collision := 0
	for unit in f.units:
		alive += int(unit.alive)
		fired += unit.shots_fired
		scan += unit.scans_us
		los += unit.los_us
		motion += unit.movement_us
		collision += unit.collision_us
	print("projectile_us=",f.ballistics.elapsed_us," intel_us=",f.intel.elapsed_us," launches=",f.ballistics.launched)
	print("tick_us=",f.tick_us," cleanup=",f.reservation_us," scan=",scan," los=",los," motion=",motion," collision=",collision," hud=",f.hud_us)
	print("deformations=",f.damage.craters.size()," rebuild_us=",f.terrain_services.relief.elapsed_us," peak_rebuild_us=",f.terrain_services.relief.worst_us)
	print("peak_static=",peak," slow_frames=",slow," worst_at_s=",spike_at," ticks=",f.field_step)
	print("max_us=",times.back()," process_ms=",1000*process_samples/times.size()," physics_ms=",1000*physics_samples/times.size()," setup_ms=",setup/times.size()," draws=",calls/times.size()," net_bytes=",OS.get_static_memory_usage()-mem," decisions=",f.tactics.decisions," size=",f.units.size()," progress=",f.time_elapsed-initial)
	print("frames=",times.size()," mean_us=",(prev-start)/float(times.size())," p95_us=",times[floori(times.size()*0.95)]," alive=",alive," shots=",fired," elapsed=",f.time_elapsed)
	print("squads_us=",f.tactics.squad_us," paths_reused=",f.navigation.path_hits," orders_us=",f.tactics.elapsed_us," navigation_us=",f.tactics.navigation_us," visual_update_us=",f.animation_us," static=",OS.get_static_memory_usage()," textures=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	if quick and "extended" in args:
		f.paused = true
		for i in 15:
			await RenderingServer.frame_post_draw
		var view_start := Time.get_ticks_usec()
		for i in 120:
			await RenderingServer.frame_post_draw
		print("paused_view_us=",(Time.get_ticks_usec()-view_start)/120.0)
	if quick:
		f.paused = true
		for u in f.units:
			if u.team==0 and u.deployed() and u.kind=="infantry" and u.shelter<0:
				f.hud.select_all(u)
				f.orders.command(KEY_T)
				var selected: int = f.selected.size()
				var command_start := Time.get_ticks_usec()
				f._order_units(Vector2(440,390))
				var command_stop := Time.get_ticks_usec()
				f.orders.toggle()
				var switch_stop := Time.get_ticks_usec()
				if f.orders.actor:
					for step in 50:
						f.orders.camera_step(1.0/60)
				print("squad=",selected," order_us=",command_stop-command_start," possess_us=",switch_stop-command_stop," camera50_us=",Time.get_ticks_usec()-switch_stop)
				f.orders.leave()
				break
		f.free()
		quit()
		return
	await capture("combined")
	f.paused = true
	var vehicle = f.units.back()
	f.hud.select_all(vehicle)
	f.camera_position = vehicle.position+Vector3(0,20,16)
	f._update_camera()
	await capture("vehicle")
	if vehicle.kit.spec.has("seats"):
		for friend in f.units:
			if friend.deployed() and friend.kind=="infantry" and friend.team==0:
				friend.position = vehicle.position+Vector3.RIGHT*4
				break
		f.orders.command(KEY_N)
		f.hud.refresh(1)
		await capture("mounted")
		f.orders.command(KEY_O)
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
				f.hud.refresh(1)
				await capture("building")
				f.damage_structure(i,100)
				f.hud.refresh(1)
				await capture("ruins")
				f.free()
				quit()
				return
		if not f.obstacles[i].garrison.occupants.is_empty():
			break
	f.free()
	quit()
