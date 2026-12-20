extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")

func _initialize() -> void:
	run.call_deferred()

func old_surface(svc: TacticalTerrainServices,p: Vector3) -> float:
	if not svc.relief.samples.is_empty():
		var cell: Vector2i = svc.relief.cell(p)
		if svc.relief.samples.has(cell):
			return svc.relief.elevation(p,cell)
	return svc.base_surface(p)

func timed(svc: TacticalTerrainServices, points: PackedVector3Array) -> float:
	var start := Time.get_ticks_usec()
	var sum := 0.0
	for p in points:
		sum += svc.surface_height(p)
	assert(is_finite(sum))
	return float(Time.get_ticks_usec()-start)/1000.0

func run() -> void:
	for row in [[81210,"temperate"],[81213,"forest"]]:
		var field = FIELD.instantiate()
		field.map_seed = row[0]
		field.map_biome = row[1]
		field.map_size = "local"
		root.add_child(field)
		field.set_process(false)
		field.set_physics_process(false)
		var s: TacticalTerrainServices = field.terrain_services
		if not s.region or s.surface_resolution<=0:
			quit(1)
			return
		var h := s.half_extent
		var pitch := 2.*h/s.surface_resolution
		var rng := RandomNumberGenerator.new()
		rng.seed = 321
		var pts := PackedVector3Array()
		for i in 60000:
			pts.append(Vector3(rng.randf_range(-h*1.02,h*1.02),0,rng.randf_range(-h*1.02,h*1.02)))
		for i in range(0,s.surface_resolution+1,4):
			for eps in [-.00003,0.,.00003]:
				for j in range(0,s.surface_resolution+1,5):
					pts.append(Vector3(-h+i*pitch+eps,0,-h+j*pitch-eps))
		for i in 20:
			for j in 20:
				pts.append(Vector3(-4.+i*.4,0,-4.+j*.4))
		for damaged in [false,true]:
			if damaged:
				s.relief.apply([{"p":[0.,0.,0.],"material":"soil","scale":1.0,"angle":0.0,"phase":0.0}])
			var count := 0
			var changed := 0
			for p in pts:
				var expected := old_surface(s,p)
				if var_to_bytes(s.surface_height(p)) != var_to_bytes(expected):
					printerr("Contour mismatch: ",p)
					quit(1)
					return
				if damaged and s.relief.samples.has(s.relief.cell(p)):
					count += 1
					if expected!=s.base_surface(p):
						changed += 1
			if damaged and (count<10 or changed<10):
				printerr("Contour damage witness missing")
				quit(1)
				return
			var times: Array[float] = []
			timed(s,pts)
			for i in 9:
				times.append(timed(s,pts))
			times.sort()
			print("CONTOUR ",row[0]," damaged=",damaged," points=",pts.size()," refined=",count,
				" altered=",changed," lookup_median_ms=",times[4])
		field.free()
		await process_frame
	print("CONTOUR PASS")
	quit()
