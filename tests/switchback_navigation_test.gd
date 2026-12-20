extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")

func _initialize() -> void:
	run.call_deferred()

func old_width(nav, points: Array[Vector3], kind: String) -> float:
	if points.is_empty():
		return 0.
	var grid: AStarGrid2D = nav.grids[kind]
	var narrowest := 99.
	for point in points:
		var c: Vector2i = nav.to_cell(point)
		var free := 0
		for radius in range(1,5):
			var clear := true
			for y in range(maxi(0,c.y-radius),mini(nav.grid_size-1,c.y+radius)+1):
				for x in range(maxi(0,c.x-radius),mini(nav.grid_size-1,c.x+radius)+1):
					if grid.is_point_solid(Vector2i(x,y)):
						clear=false
						break
				if not clear:
					break
			if not clear:
				break
			free=radius
		if free==0:
			return 0.
		narrowest=minf(narrowest,float(free)*nav.cell_size*2.)
	return narrowest

func time_routes(nav, jobs: Array, old: bool) -> float:
	var start := Time.get_ticks_usec()
	var accum := 0.
	for i in 80:
		for row in jobs:
			accum += old_width(nav,row[1],row[0]) if old else nav.corridor_width(row[1],row[0])
	assert(accum>=0.)
	return float(Time.get_ticks_usec()-start)/1000.

func check_corner() -> bool:
	var nav := preload("res://src/tactical/tactical_navigation.gd").new()
	nav.grid_size=9
	nav.cell_size=18.
	nav.half_extent=81.
	var grid := AStarGrid2D.new()
	grid.region=Rect2i(0,0,9,9)
	grid.update()
	nav.grids["infantry"]=grid
	var pts: Array[Vector3]=[nav.to_world(Vector2i.ZERO)]
	if nav.corridor_width(pts,"infantry")!=99.:
		return false
	# In a clipped square this is on the in-map vertical edge. Never
	# reinterpret it as a wall on the off-map side of the tiny footprint.
	grid.set_point_solid(Vector2i(0,3),true)
	if nav.corridor_width(pts,"infantry")!=72.:
		return false
	grid.set_point_solid(Vector2i(1,0),true)
	return nav.corridor_width(pts,"infantry")==0.

func run() -> void:
	if not check_corner():
		printerr("SWITCHBACK clipped corner or width cap mismatch")
		quit(1)
		return
	for row in [[81210,"temperate"],[81213,"forest"],[81212,"snow"]]:
		var f = FIELD.instantiate()
		f.map_seed=row[0]
		f.map_biome=row[1]
		f.map_size="local"
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		var nav = f.navigation
		var jobs := []
		var routes := 0
		for kind: String in ["infantry","vehicle"]:
			for target in f.procedural_objectives+[f.red_spawn]:
				var route: Array[Vector3]=nav.route(f.blue_spawn,target,kind)
				if route.size()>5:
					jobs.append([kind,route])
					routes+=1
			var rng := RandomNumberGenerator.new()
			rng.seed=row[0]
			for i in 336:
				var point: Array[Vector3] = [nav.to_world(Vector2i(rng.randi_range(0,nav.grid_size-1),rng.randi_range(0,nav.grid_size-1)))]
				jobs.append([kind,point])
			for cell in [Vector2i.ZERO,Vector2i(nav.grid_size-1,0),Vector2i(0,nav.grid_size-1),Vector2i.ONE*(nav.grid_size-1)]:
				var point: Array[Vector3]=[nav.to_world(cell)]
				jobs.append([kind,point])
		if routes<4:
			printerr("SWITCHBACK missing real generated routes")
			quit(1)
			return
		for job in jobs:
			if nav.corridor_width(job[1],job[0])!=old_width(nav,job[1],job[0]):
				printerr("SWITCHBACK clearance mismatch")
				quit(1)
				return
		var open: Array[Vector3] = []
		for job in jobs:
			if nav.corridor_width(job[1],job[0])>0 and job[0]=="infantry":
				open.assign(job[1])
				break
		if open.is_empty():
			printerr("SWITCHBACK missing dynamic route witness")
			quit(1)
			return
		var target_cell: Vector2i = nav.to_cell(open.back())
		nav.grids.infantry.set_point_solid(target_cell,true)
		if nav.corridor_width(open,"infantry")!=0.0:
			printerr("SWITCHBACK stale blocked-route clearance")
			quit(1)
			return
		nav.grids.infantry.set_point_solid(target_cell,false)
		var times: Array[float] = []
		for old in [true,false,false,true]:
			times.append(time_routes(nav,jobs,old))
		print("SWITCHBACK ",row[0]," jobs=",jobs.size()," real_routes=",routes,
			" stock_ms=",(times[0]+times[3])*.5," current_ms=",(times[1]+times[2])*.5)
		f.free()
		await process_frame
	print("SWITCHBACK PASS")
	quit()
