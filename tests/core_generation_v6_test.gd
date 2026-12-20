extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GEN := preload("res://src/tactical/generation/procedural_battlefield.gd")
const ENTRY := preload("res://src/tactical/entry_zone.gd")
const EXPECTED := {
	81210:"4a461bbf9e13077c1ab46150097a9e6f39cf7fc615b5405b1fe20efcd0b43b3b",
	81214:"b8460ffd4c686d69510093dd468e0088738f7d5fe3abbe02e09d5f7ff8a9c8ac",
	81213:"d43b1f35416efeca7ced796168c6407cd7bdf2414b4f2f66ef45177dc69c7f8d",
}
var faults := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		faults+=1
		printerr(message)

func sampled(row: Array, marks: Dictionary = {}):
	var field = FIELD.instantiate()
	field.map_seed=row[0]
	field.map_size=row[1]
	field.map_biome=row[2]
	field.strategic_region_metadata=""
	if not marks.is_empty():
		field.campaign={"snapshot":{},"terrain_changes":marks,"counters":[],"blue_count":0}
	root.add_child(field)
	field.set_physics_process(false)
	field.set_process(false)
	return field

func run() -> void:
	for row in [[81210,"small","temperate"],[81214,"local","temperate"],[81213,"huge","forest"],[81215,"sector","desert"],[81212,"large","snow"]]:
		var fresh = sampled(row, {"district_version":6,"profile": row[2] if row[2]!="temperate" else "mixed","legacy_layout":false,"clear_routes":true,"impacts":[],"holes":[],"walls":[],"removed":[],"version":2,"seed":row[0],"map_size":row[1]})
		var gen = fresh.battlefield_generator
		var heightfield: TacticalTerrainServices = fresh.terrain_services
		check(gen.district_version==6 and heightfield.region.formations!=null,"A saved v6 district retains its current landforms")
		var marks: Dictionary = JSON.parse_string(JSON.stringify(fresh.damage.snapshot(fresh)))
		check(fresh.damage.valid(marks) and marks.district_version==6,"v6 must survive terrain snapshot validation")
		var replay = sampled(row,marks)
		check(replay.battlefield_generator.district_version==6 and replay.terrain_services.surface_vertices==heightfield.surface_vertices,"v6 save replay must restore exact vertices")
		var old_marks := marks.duplicate(true)
		old_marks.district_version=5
		var legacy = sampled(row,old_marks)
		var old = legacy.battlefield_generator
		var old_surface: TacticalTerrainServices = legacy.terrain_services
		check(old.district_version==5 and old_surface.region.formations==null and heightfield.surface_vertices!=old_surface.surface_vertices,
			"v5 replay must not silently acquire v6 landforms")
		if EXPECTED.has(row[0]):
			var hash := HashingContext.new()
			hash.start(HashingContext.HASH_SHA256)
			hash.update(old_surface.surface_vertices.to_byte_array())
			check(hash.finish().hex_encode()==EXPECTED[row[0]],"Published pre-v6 geometry fingerprint changed")
		check(gen.district.raster.get_data()==old.district.raster.get_data() and gen.district.roads==old.district.roads
			and gen.landscape.battle_crop==old.landscape.battle_crop,"v6 changed road layout, crop or regional land use")
		for road: Dictionary in gen.district.roads+gen.district.water_lines:
			var midpoint: Vector2 = (road.a+road.b)*.5
			check(is_equal_approx(heightfield.region.graded(midpoint,gen.district),old_surface.region.graded(midpoint,old.district)),"v6 changed centerline grade")
		for unit in fresh.units:
			check(ENTRY.clear(fresh,unit.position,unit.kind),"v6 deployment must remain clear")
		for kind in ["infantry","vehicle"]:
			for target in fresh.procedural_objectives+[fresh.red_spawn]:
				var route: Array[Vector3]=fresh.navigation.route(fresh.blue_spawn,target,kind)
				check(not route.is_empty() and route[-1].distance_to(target)<15.,"v6 severed an important path")
		print("Generation v6 seed=",row[0]," climate=",row[2]," legacy fingerprint verified=",EXPECTED.has(row[0]))
		legacy.free()
		replay.free()
		fresh.free()
		await process_frame
	print("Core generation v6 failures=",faults)
	quit(int(faults!=0))