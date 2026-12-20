extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ENTRY := preload("res://src/tactical/entry_zone.gd")
const D := preload("res://src/tactical/generation/district.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, line: String) -> void:
	if not ok:
		errors+=1
		printerr(line)

func field_for(row: Array, marks: Dictionary = {}):
	var field = FIELD.instantiate()
	field.map_seed=row[0]
	field.map_size=row[1]
	field.map_biome=row[2]
	field.strategic_region_metadata=""
	if not marks.is_empty():
		field.campaign={"snapshot":{},"terrain_changes":marks,"counters":[],"blue_count":0}
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	return field

func check_routes(field) -> void:
	for unit in field.units:
		verify(ENTRY.clear(field,unit.position,unit.kind),"Invalid deployment in v7")
	for kind in ["infantry","vehicle"]:
		for goal in field.procedural_objectives+[field.red_spawn]:
			var points: Array[Vector3]=field.navigation.route(field.blue_spawn,goal,kind)
			verify(not points.is_empty() and points[-1].distance_to(goal)<15.,"Critical route severed in v7")

func check_graph(district) -> void:
	var graph := {}
	for road in district.roads:
		if not graph.has(road.a):
			graph[road.a]=[]
		if not graph.has(road.b):
			graph[road.b]=[]
		graph[road.a].append(road.b)
		graph[road.b].append(road.a)
	var seen := {}
	var queue := [district.hubs.front()]
	while not queue.is_empty():
		var node: Vector2=queue.pop_back()
		if not seen.has(node) and graph.has(node):
			seen[node]=true
			queue.append_array(graph[node])
	verify(seen.size()==graph.size() and district.hubs.all(func(p): return seen.has(p)),"Detached village roads")

func run() -> void:
	var styles := {}
	var greens := 0
	for row in [[81213,"huge","forest"],[81214,"local","temperate"],[81215,"sector","desert"],[81211,"large","urban"],[81210,"small","temperate"]]:
		var f = field_for(row, {"district_version":7,"profile": row[2] if row[2]!="temperate" else "mixed","legacy_layout":false,"clear_routes":true,"impacts":[],"holes":[],"walls":[],"removed":[],"version":2,"seed":row[0],"map_size":row[1]})
		var g = f.battlefield_generator
		var plan = g.district
		verify(g.district_version==7 and not plan.settlement_style.is_empty() and plan.settlement_centers.size()>=2,
			"Saved v7 battle did not retain the v7 village plan")
		check_graph(plan)
		check_routes(f)
		for patch in plan.settlement_greens:
			var at: Vector2=patch[0]
			var mark: Color=plan.sample(Vector3(at.x,0.,at.y))
			verify(absf(mark.a-D.REGIONAL_GRASS)<.015,"Village common not using regional grass")
			verify(plan.accepted.all(func(lot): return at.distance_to(lot[0])>=float(patch[1])+float(lot[1])),
				"Village lot grew over a common")
		greens+=plan.settlement_greens.size()
		styles[plan.settlement_style]=true
		var count := [0,0,0]
		var crop_chosen: int=plan.battle_crop
		var land: Image=plan.raster
		for y in range(0,land.get_height(),15):
			for x in range(0,land.get_width(),15):
				var code := land.get_pixel(x,y).a
				var family := D.CROP_MARKS.find(snappedf(code,.01))
				if family>=0:
					count[family]+=1
		verify(crop_chosen>=0 and count[(crop_chosen+1)%3]+count[(crop_chosen+2)%3]==0,"A v7 settlement introduced a second crop family")
		var marks: Dictionary=JSON.parse_string(JSON.stringify(f.damage.snapshot(f)))
		verify(marks.district_version==7 and f.damage.valid(marks),"Settings for a v7 save were rejected")
		var replay=field_for(row,marks)
		var next=replay.battlefield_generator.district
		verify(next.settlement_style==plan.settlement_style and next.settlement_greens==plan.settlement_greens and next.roads==plan.roads
			and next.accepted==plan.accepted and replay.terrain_services.surface_vertices==f.terrain_services.surface_vertices,
			"Saved v7 replay changed generated coordinates/plots")
		var older_marks:=marks.duplicate(true)
		older_marks.district_version=6
		var older=field_for(row,older_marks)
		var old=older.battlefield_generator.district
		verify(old.settlement_style.is_empty() and old.settlement_greens.is_empty(),"Historic v6 save adopted v7 settlements")
		verify(plan.roads.slice(0,old.roads.size())==old.roads and plan.battle_crop==old.battle_crop,
			"v7 removed a through-road or changed the battle's crop family")
		if row[1]!="small":
			verify(plan.roads.size()>old.roads.size() and plan.accepted.size()>=old.accepted.size(),"A substantial v7 village should gain connected lanes and plots")
		print("v7 seed=",row[0]," style=",plan.settlement_style," plots=",plan.accepted.size()," previous=",old.accepted.size()," greens=",plan.settlement_greens.size()," roads=",plan.roads.size()," previous roads=",old.roads.size())
		older.free()
		replay.free()
		f.free()
		await process_frame
	verify(styles.size()==4 and greens>=4,"The seed sweep did not exercise all village styles and greens")
	print("Core settlement v7 failures=",errors)
	quit(int(errors!=0))