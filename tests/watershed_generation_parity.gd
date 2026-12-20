extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ok := true
	for row in [[81210,"temperate"],[81213,"forest"],[81215,"desert"],[81212,"snow"]]:
		var field = FIELD.instantiate()
		field.map_seed=row[0]
		field.map_biome=row[1]
		field.map_size="local"
		root.add_child(field)
		field.set_process(false)
		field.set_physics_process(false)
		var g = field.battlefield_generator
		var d = g.district
		var paths: Array = []
		for kind in ["infantry","vehicle"]:
			for target in field.procedural_objectives+[field.red_spawn]:
				paths.append(field.navigation.route(field.blue_spawn,target,kind))
		var record := HashingContext.new()
		record.start(HashingContext.HASH_SHA256)
		record.update(var_to_bytes([g.terrain_services.surface_vertices,d.raster.get_data(),d.roads,d.water_lines,
			d.battle_crop,paths,field.damage.snapshot(field)]))
		ok = ok and not d.roads.is_empty() and not paths.is_empty() and g.terrain_services.surface_vertices.size()>0
		print("WATERSHED_PARITY ",row[0]," ",row[1]," ",record.finish().hex_encode())
		field.free()
		await process_frame
	quit(0 if ok else 1)
