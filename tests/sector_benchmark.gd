extends SceneTree
## Optional sector exercise. Pass -- 72, 150 or 300. Headless runs movement
## to completion. A graphical run measures the opening maneuver at 1080p.
const Entry = preload("res://src/tactical/entry_zone.gd")
const Rifle = {"kind":"infantry","item":"rifle_squad","amount":4}
const Tank = {"kind":"vehicle","item":"main_battle_tank","amount":1}
var f
var count := 72

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if OS.get_cmdline_user_args():
		count = int(OS.get_cmdline_user_args()[0])
	assert(count in [72,150,300])
	var graphics := DisplayServer.get_name()!="headless"
	if graphics:
		root.borderless = true
		root.size = Vector2i(1920,1080)
	var team := []
	var armor := int(count/12)
	for i in count/2:
		team.append((Tank if i<armor else Rifle).duplicate())
	f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.campaign = {"snapshot":{},"participants":["a","b"],"waves":{},"map_size":"sector",
		"blue_count":team.size(),"counters":team+team.duplicate(true)}
	f.map_size = f.campaign.map_size
	f.field_control = true
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	await physics_frame
	assert(f.units.size()==count and f.battlefield_half==1000)
	var gap := INF
	for i in count:
		var u = f.units[i]
		assert(Entry.clear(f,u.position,u.kind))
		assert(not f.navigation.grids[u.kind].is_point_solid(f.navigation.to_cell(u.position)))
		assert(u.position.z*(1 if u.team==0 else -1)>=750.)
		for j in i:
			var v = f.units[j]
			assert(Entry.separated(u.position,v.position,u.kind,v.kind,0.))
			if u.team!=v.team:
				gap = minf(gap,Vector2(u.position.x-v.position.x,u.position.z-v.position.z).length())
	f.neighborhood.rebuild(f.units)
	f.intel.advance(f)
	assert(f.intel.contacts[0].is_empty() and f.intel.contacts[1].is_empty())
	var wave := [Rifle,Rifle,Tank]
	var entries := Entry.positions(f,wave,-1)
	assert(entries.size()==3 and entries[0].z>750)
	print("actors=",count," nearest enemy m=",gap," reinforcement=",entries)
	if "--restore" in OS.get_cmdline_user_args():
		if not await round_trip():
			quit(1)
			return
	elif graphics:
		if not await benchmark():
			quit(1)
			return
	else:
		for i in wave.size():
			f._spawn_unit(0,wave[i].kind,entries[i],wave[i].item)
		if not await exercise(armor):
			f.free()
			quit(1)
			return
	f.free()
	print("Sector check passed.")
	quit()

func round_trip() -> bool:
	# Exercise a partial AI batch, outstanding routes and a terrain delta.
	for i in 8:
		f._step_field(1./60.)
	f.damage.crater(f,Vector3(25,0,15))
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(f.snapshot_field()))
	var record: Dictionary = f.campaign
	record.snapshot = snapshot
	assert(snapshot.route_slice>0 and snapshot.terrain_changes.map_size=="sector")
	f.free()
	f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.map_size = record.map_size
	f.campaign = record
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	await physics_frame
	assert(f.battlefield_half==1000 and f.damage.craters.size()==1 and f.units.size()==count)
	assert(f.tactics.route_slice==snapshot.route_slice and f.tactics.cohort==snapshot.cohort)
	var moving := 0
	for i in count:
		var u = f.units[i]
		var saved = snapshot.units[i]
		assert(u.position.distance_to(f.ballistics.vec(saved.pos))<.01)
		assert(u.path.size()==saved.path.size() and u.kit.rounds()[0]==saved.kit.pools[u.kit.spec.arms[u.kit.slot]][0])
		if u.path:
			moving += 1
	assert(moving>0 and f.intel.contacts[0].is_empty())
	f._step_field(1./60.)
	assert(f.field_step==9 and not f.ended)
	print("Restored actors=",count," moving=",moving," route slice=",snapshot.route_slice)
	# Exercise the wheeled chase camera outside the saved test roster.
	f.field_control = true
	for item in ["dragoon","btr82at"]:
		var slots := Entry.positions(f,[Tank],1)
		assert(slots.size()==1)
		f._spawn_unit(0,"vehicle",slots[0],item)
		var carrier = f.units.back()
		f.hud.select_all(carrier)
		f.orders.toggle()
		assert(f.orders.actor==carrier and not f.orders.first_person and f.direct.captured)
		f.orders.leave()
		assert(not f.direct.captured)
	return true

func exercise(armor: int) -> bool:
	# Isolate movement from combat. Leave all other actors in place as obstacles.
	var walkers := [f.units[armor],f.units[armor+1],f.units[armor+2],f.units[0],f.units[count],f.units[count+2]]
	var nav := Time.get_ticks_usec()
	for i in walkers.size():
		var u = walkers[i]
		u.stance = 0
		var point: Vector3 = f.objectives.objectives[maxi(i-2,0)%3].position
		var goal: Vector3 = point+Vector3.RIGHT*[-9,0,9,0,0,20][i]
		var path = f.replan_unit_route(u.position,goal,u.kind,u.tactical_id)
		assert(not path.is_empty() and path.back().distance_to(goal)<25.)
		u.order_move(path)
	walkers[0].stuck_seconds = 2.2
	print("six paths ms=",(Time.get_ticks_usec()-nav)/1000.)
	var replanned := false
	var left := walkers.duplicate()
	for step in 27000:
		if step%5==0:
			await physics_frame
		f.field_step += 1
		f.time_elapsed += 1./60.
		f.neighborhood.rebuild(f.units)
		for u in left.duplicate():
			u.tick(1./60.,f.units,f.navigation.grids[u.kind],f.obstacles,f.battlefield_half,f,f.neighborhood)
			if u==walkers[0] and u.replan_cooldown>0:
				replanned = true
			if Vector2(u.position.x-u.move_goal.x,u.position.z-u.move_goal.z).length()<3. and u.path_index>=u.path.size()-1:
				print(u.tactical_id," ",u.kind," arrived ",u.position," time ",snappedf(f.time_elapsed,.1))
				left.erase(u)
		if left.is_empty():
			break
	for u in left:
		for peer in f.units:
			if u!=peer and u.position.distance_to(peer.position)<5:
				print("peer ",peer.tactical_id," ",peer.position)
		print("terrain ",f.terrain_movement_multiplier(u.position,u.kind)," speed ",u.velocity," stuck ",u.stuck_seconds)
		print("stalled ",u.tactical_id," at ",u.position," goal ",u.move_goal," next ",u.path.slice(u.path_index,u.path_index+2))
	if not left.is_empty() or not replanned:
		push_error("Route did not complete")
		return false
	for i in 3:
		assert(walkers[i].position.distance_to(walkers[1].position)<20.)
	return true

func benchmark() -> bool:
	if count==72:
		# Observer-only capture with simulation stopped. Restore visibility before timing.
		f.hud.hide()
		var original: Transform3D = f.camera.global_transform
		var visibility: Array = f.units.map(func(u): return u.visible)
		for side in 2:
			for u in f.units:
				u.visible = u.team==side
			var base: Vector3 = f.blue_spawn if side==0 else f.red_spawn
			f.camera.position = base+Vector3(48,80,42 if side==0 else -42)
			f.camera.look_at(base+Vector3(0,0,-43 if side==0 else 43))
			for frame in 6:
				await RenderingServer.frame_post_draw
			var pic := root.get_texture().get_image()
			var path := "res://tools/reports/".path_join("control61_blue" if side==0 else "control61_red")
			assert(pic.save_png(path+".png")==OK)
			pic.resize(800,450,Image.INTERPOLATE_LANCZOS)
			pic.save_png(path+"_small.png")
		for i in count:
			f.units[i].visible = visibility[i]
		f.camera.global_transform = original
		f.hud.show()
	for frame in 10:
		await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image().get_size()
	print("Measured viewport ",pixels)
	assert(pixels==Vector2i(1920,1080))
	var times := []
	var start := Time.get_ticks_usec()
	var last := start
	f.set_process(true)
	f.set_physics_process(true)
	while last-start<12000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-last)/1000.)
		last = now
	times.sort()
	assert(f.tactics.decisions>0 and f.field_step>0)
	print("actors=%d frames=%d avg=%.1f min=%.1f p95ms=%.2f maxms=%.2f staticMiB=%.1f routes=%d totalNavMs=%.2f ticks=%d" % [
		count,times.size(),times.size()*1e6/(last-start),1000./times.back(),times[int(times.size()*.95)],times.back(),
		OS.get_static_memory_usage()/1048576.,f.tactics.decisions,f.tactics.navigation_us/1000.,f.field_step])
	await process_frame
	return true
