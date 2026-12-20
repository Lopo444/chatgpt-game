extends SceneTree
const FORM := preload("res://src/tactical/generation/experimental_relief_formations.gd")
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ENTRY := preload("res://src/tactical/entry_zone.gd")
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func build(seed: int, size: String, biome: String):
	var field = FIELD.instantiate()
	field.map_size=size
	field.map_biome=biome
	field.map_seed=seed
	field.strategic_region_metadata=""
	Engine.set_meta(FORM.LEGACY_REVIEW_META,true)
	root.add_child(field)
	Engine.remove_meta(FORM.LEGACY_REVIEW_META)
	field.set_physics_process(false)
	return field

func check(ok: bool, reason: String) -> void:
	if not ok:
		failed+=1
		printerr(reason)

func run() -> void:
	if FORM.FLAG not in OS.get_cmdline_user_args():
		quit(2)
		return
	var profiles := {}
	for row in [[81210,"small","temperate"],[81214,"local","temperate"],[81213,"huge","forest"]]:
		var baseline = build(row[0],row[1],row[2])
		var original: TacticalTerrainServices = baseline.terrain_services
		var base = baseline.battlefield_generator
		check(not original.region.formations,"Flag alone must not change ordinary battles")
		Engine.set_meta(FORM.REVIEW_META,true)
		var candidate = build(row[0],row[1],row[2])
		Engine.remove_meta(FORM.REVIEW_META)
		var gen = candidate.battlefield_generator
		var active: TacticalTerrainServices = candidate.terrain_services
		if not active.region.formations:
			check(false,"Pilot relief not attached")
			baseline.free()
			candidate.free()
			continue
		profiles[active.region.formations.mode]=true
		check(base.district.raster.get_data()==gen.district.raster.get_data()
			and base.district.roads==gen.district.roads and base.landscape.battle_crop==gen.landscape.battle_crop,
			"Terrain profile changed the approved road layout or land use")
		var changed := 0
		var largest := 0.
		for i in active.surface_vertices.size():
			var shift := absf(active.surface_vertices[i].y-original.surface_vertices[i].y)
			if shift>.035:
				changed+=1
			largest=maxf(shift,largest)
		check(changed>7 and largest<=active.region.formations.amplitude+.001,"Expected bounded and perceptible terrain changes")
		for road: Dictionary in gen.district.roads+gen.district.water_lines:
			var mid: Vector2 = (road.a+road.b)*.5
			check(is_equal_approx(active.region.graded(mid,gen.district),original.region.graded(mid,base.district)),
				"Expected exact road and stream center grading")
		for unit in candidate.units:
			check(ENTRY.clear(candidate,unit.position,unit.kind),"Deployment must remain clear")
		for who in ["infantry","vehicle"]:
			for target in candidate.procedural_objectives+[candidate.red_spawn]:
				var route: PackedVector3Array = candidate.navigation.route(candidate.blue_spawn,target,who)
				check(not route.is_empty() and route[-1].distance_to(target)<15.,"Route disconnected after changing relief")
		print("Relief seed=",row[0]," mode=",active.region.formations.mode," vertices_changed=",changed," max_metres=",largest)
		baseline.free()
		candidate.free()
		await process_frame
	check(profiles.size()>=2,"Need more than one seeded formation")
	print("Terrain relief failures: ",failed)
	quit(0 if failed==0 else 1)