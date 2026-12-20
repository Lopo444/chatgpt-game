extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ENTRY := preload("res://src/tactical/entry_zone.gd")
var faults := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		faults+=1
		printerr(reason)

func build(row: Array, marks: Dictionary = {}):
	var f = FIELD.instantiate()
	f.map_seed=row[0]
	f.map_size=row[1]
	f.map_biome=row[2]
	f.strategic_region_metadata=""
	if not marks.is_empty():
		f.campaign={"snapshot":{},"terrain_changes":marks,"counters":[],"blue_count":0}
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	return f

func same_allocation(current: Image, previous: Image) -> bool:
	var a := current.get_data()
	var b := previous.get_data()
	if a.size()!=b.size():
		return false
	for i in range(0,a.size(),4):
		if a[i]!=b[i] or a[i+1]!=b[i+1] or a[i+3]!=b[i+3]:
			return false
	return true

func test_routes(f) -> void:
	for unit in f.units:
		check(ENTRY.clear(f,unit.position,unit.kind),"A rotated frontage obstructed deployment")
	for who in ["infantry","vehicle"]:
		for goal in f.procedural_objectives+[f.red_spawn]:
			var path: Array[Vector3]=f.navigation.route(f.blue_spawn,goal,who)
			check(not path.is_empty() and path[-1].distance_to(goal)<15.,"A rotated frontage disconnected a major route")

func run() -> void:
	var categories := {}
	var widened := 0
	for row in [[81213,"huge","forest"],[81214,"local","temperate"],[81215,"sector","desert"],[81211,"large","urban"],[81210,"small","temperate"]]:
		var f=build(row)
		var gen=f.battlefield_generator
		var d=gen.district
		check(gen.district_version==8 and not d.frontages.is_empty(),"Fresh normal generation did not produce street frontage")
		var by_center := {}
		for item: Dictionary in f.obstacles:
			if item.kind=="building":
				by_center[Vector2(item.position.x,item.position.z)]=item
		var painted := 0
		for front: Dictionary in d.frontages:
			categories[front.role]=true
			var item: Dictionary=by_center.get(front.center,{})
			var desired: Vector2=front.center.direction_to(front.target)
			var on_road: float=Geometry2D.get_closest_point_to_segment(front.target,front.street_a,front.street_b).distance_to(front.target)
			check(not item.is_empty() and on_road<.015,"A frontage did not resolve to an actual generated lot/street")
			if not item.is_empty():
				var axis: Vector3=item.node.global_basis.z
				check(Vector2(axis.x,axis.z).dot(desired)>.999 and item.node.get_meta("street_frontage")==front.role,"The actual building front does not face its street")
			if front.painted:
				painted+=1
				if front.role=="service apron":
					widened+=1
		var marks: Dictionary=JSON.parse_string(JSON.stringify(f.damage.snapshot(f)))
		check(marks.district_version==8 and f.damage.valid(marks),"V8 save record was rejected")
		var old: Dictionary=marks.duplicate(true)
		old.district_version=7
		var prior=build(row,old)
		var before=prior.battlefield_generator.district
		check(before.frontages.is_empty() and prior.battlefield_generator.district_version==7,"An older save adopted v8 street alignment")
		check(d.accepted==before.accepted and d.roads==before.roads and d.settlement_greens==before.settlement_greens
			and d.battle_crop==before.battle_crop and same_allocation(d.raster,before.raster)
			and f.terrain_services.surface_vertices==prior.terrain_services.surface_vertices,
			"Street frontage altered plot placement, road network, actual terrain, or land allocation")
		var prior_buildings: Array=prior.obstacles.filter(func(item): return item.kind=="building")
		var now_buildings: Array=f.obstacles.filter(func(item): return item.kind=="building")
		var turned := 0
		for i in mini(prior_buildings.size(),now_buildings.size()):
			var a: Dictionary=prior_buildings[i]
			var b: Dictionary=now_buildings[i]
			check(a.position==b.position and footprint(a.node)==footprint(b.node) and a.garrison.capacity==b.garrison.capacity,
				"An aligned frontage changed a real building’s footprint or seating")
			if not is_equal_approx(a.node.rotation.y,b.node.rotation.y):
				turned+=1
		check(turned>0,"No real structures changed heading")
		test_routes(f)
		var replay=build(row,marks)
		check(replay.battlefield_generator.district.frontages==d.frontages and replay.battlefield_generator.district.raster.get_data()==d.raster.get_data(),"Saved v8 frontage failed exact replay")
		print("Frontage v8 seed=",row[0]," bound=",d.frontages.size()," turned=",turned," approach paint=",painted)
		replay.free()
		prior.free()
		f.free()
		await process_frame
	check(categories.size()>=3 and widened>0,"Seed sweep missed diverse or utility frontage")
	print("Core frontage v8 failures=",faults)
	quit(int(faults!=0))

func footprint(body: Node) -> Vector3:
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			return child.shape.size
	return Vector3.INF