extends SceneTree
## Script-only baseline. Normal Quick Battle scene, no alternate tutorial/controller.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const CASES := [
	[81214,"local","temperate"],
	[81213,"large","forest"],
	[81215,"sector","desert"],
	[81212,"large","snow"],
]
var test_errors := 0

func _initialize() -> void:
	_run.call_deferred()

func expect(condition: bool, reason: String) -> void:
	if not condition:
		test_errors += 1
		printerr(reason)

func _run() -> void:
	root.size = Vector2i(1280,720)
	for spec: Array in CASES:
		var first: Dictionary = await _sample(spec)
		var second: Dictionary = await _sample(spec)
		expect(first.get("signature")!=null and first.get("signature")==second.get("signature"),
			"Generated AI decision signature diverged after identical reconstruction: %s" % [spec])
		print("GENERATED_AI_SAMPLE ",JSON.stringify(first))
		print("GENERATED_AI_REPEAT ",JSON.stringify(second))
	print("GENERATED_AI_BENCHMARK errors=",test_errors)
	quit(int(test_errors!=0))

func _sample(spec: Array) -> Dictionary:
	var field = FIELD.instantiate()
	field.map_seed = spec[0]
	field.map_size = spec[1]
	field.map_biome = spec[2]
	field.strategic_region_metadata = ""
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	await physics_frame
	var nav = field.navigation
	var ai = field.tactics
	var normal: bool = field.campaign.is_empty() and field.objectives.objectives.size()>=3
	expect(normal,"Benchmark did not launch a generated Quick Battle")
	var roster: Array = field.units
	var blue := roster.filter(func(u): return u.team==0 and u.deployed())
	var red := roster.filter(func(u): return u.team==1 and u.deployed() and u.kind=="infantry")
	if blue.size()<6 or red.size()<6:
		expect(false,"Unexpected regular field roster")
		field.queue_free()
		return {}
	var stock := {}
	var counted := {}
	for u: TacticalUnit in red:
		if counted.has(u.kit.squad) or u.kit.detached:
			continue
		counted[u.kit.squad] = true
		var legacy: Vector3 = ai.objective(field,u,field.red_spawn)
		var objective: int = field.objectives.objectives.find_custom(func(point): return point.position==legacy)
		stock[objective] = int(stock.get(objective,0))+1
	var cost: Array[int] = []
	var signature: Array = []
	var occupancy := {}
	for i in 24:
		var timer := Time.get_ticks_usec()
		ai.coordinate(field)
		cost.append(Time.get_ticks_usec()-timer)
		var claims: Array = ai.objective_snapshot()
		if i==0:
			signature.append(claims)
			for claim: Array in claims:
				if claim[0]==1:
					occupancy[claim[2]] = int(occupancy.get(claim[2],0))+1
		else:
			expect(claims==signature[0],"Identical AI inputs produced churn: %s" % [spec])
	expect(not occupancy.is_empty(),"No autonomous objective baseline was assigned")
	expect(occupancy.values().max()<=stock.values().max(),"Coordination crowded an objective more than the legacy policy")
	cost.sort()
	# Run actual fixed decision slices and record the assigned path endpoints.
	for i in 4:
		ai.advance(field)
	var ai_paths := 0
	var endpoint_signature: Array = []
	for u: TacticalUnit in red:
		if not u.path.is_empty():
			ai_paths+=1
			endpoint_signature.append([u.tactical_id,u.path.size(),str(nav.to_cell(u.path.back()))])
	expect(ai_paths>0,"No actual routes from ordinary AI decisions")
	signature.append(endpoint_signature)
	var manual := _manual(field,blue)
	var retry := _recovery(field,red)
	signature.append(manual)
	signature.append(retry)
	var hash := JSON.stringify(signature).sha256_text()
	var metrics := {"seed":spec[0],"size":spec[1],"biome":spec[2],"actors":roster.size(),
		"squads":counted.size(),"stock":stock,"assigned":occupancy,
		"auto_paths":ai_paths,"coordinate_us_p50":cost[cost.size()/2],
		"coordinate_us_p95":cost[ceili(cost.size()*.95)-1],"manual":manual,
		"recovery":retry,"signature":hash}
	field.queue_free()
	await process_frame
	return metrics

func _manual(field, blue: Array) -> Dictionary:
	var nav = field.navigation
	var actors := blue.slice(0,6)
	field.hud.select_group(actors)
	var start: Vector3 = actors[0].global_position
	var target := start+Vector3(24.,0.,-24.)
	var camera: Camera3D = field.camera
	camera.global_position=target+Vector3.UP*90.
	camera.look_at(target,Vector3.FORWARD)
	var screen := camera.unproject_position(target)
	_click(field,screen)
	var accepted := {}
	for u: TacticalUnit in actors:
		if not u.path.is_empty():
			accepted[u.tactical_id] = [u.path.duplicate(),u.intent,u.move_goal]
	expect(not accepted.is_empty(),"No eligible real manual routes were accepted")
	var unsafe: Vector3 = target+Vector3(14.,0.,-12.)
	var rejected: Dictionary = {"position":unsafe,"radius":56.}
	nav.refresh_blocker(rejected,field.obstacles+[rejected])
	camera.global_position=unsafe+Vector3.UP*90.
	camera.look_at(unsafe,Vector3.FORWARD)
	_click(field,camera.unproject_position(unsafe))
	var kept := 0
	for u: TacticalUnit in actors:
		var original: Array = accepted.get(u.tactical_id,[])
		if not original.is_empty() and [u.path,u.intent,u.move_goal]==original:
			kept += 1
	expect(kept==accepted.size(),"Rejected player replacement overwrote an existing accepted route")
	nav.refresh_blocker(rejected,field.obstacles)
	for i in 4:
		field.tactics.advance(field)
	for u: TacticalUnit in actors:
		if accepted.has(u.tactical_id):
			expect([u.path,u.intent,u.move_goal]==accepted[u.tactical_id] and u.auto_route.is_empty(),
				"Automatic decisions took ownership of a manual route")
	return {"accepted":accepted.size(),"preserved":kept}

func _click(field, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = point
	field._unhandled_input(event)

func _recovery(field, red: Array) -> Dictionary:
	var nav = field.navigation
	var r = field.tactics.recovery
	var grid: AStarGrid2D = nav.grids.infantry
	var u: TacticalUnit = red[0]
	var source: Vector2i = nav.to_cell(u.position)
	var goal := Vector3.INF
	for direction in [Vector2i(0,-9),Vector2i(0,9),Vector2i(9,0),Vector2i(-9,0),Vector2i(7,7),Vector2i(-7,-7)]:
		var cell: Vector2i = source+direction
		if grid.region.has_point(cell) and not grid.is_point_solid(cell):
			var p: Vector3 = nav.to_world(cell)
			if nav.route(u.position,p,"infantry").size()>=6:
				goal=p
				break
	if not goal.is_finite():
		expect(false,"No generated route long enough to test geometry changes")
		return {}
	r.dispatch(field,u,goal,false,false)
	var original: Array = u.path.duplicate()
	if original.size()<6:
		expect(false,"Generated recovery route was not generated by the real service")
		return {}
	var route_block: Dictionary = {"position":original[2],"radius":2.5}
	nav.refresh_blocker(route_block,field.obstacles+[route_block])
	r.begin_slice()
	var sees_block: bool = r.pending(field,u)
	var changed: bool = u.path!=original
	expect(sees_block and changed,"Automatic service did not see and respond to a changed waypoint")
	nav.refresh_blocker(route_block,field.obstacles)
	var goal_block: Dictionary = {"position":goal,"radius":12.}
	nav.refresh_blocker(goal_block,field.obstacles+[goal_block])
	u.stuck_seconds = 2.1
	r.begin_slice()
	r.pending(field,u)
	var reason: String = u.auto_route.get("reason","")
	expect(u.path.is_empty() and reason=="goal_blocked","Unreachable exact goal was not parked")
	var queries_before: int = r.queries
	for i in 6:
		field.time_elapsed+=.1
		r.begin_slice()
		r.pending(field,u)
	var waiting_queries: int = r.queries-queries_before
	expect(waiting_queries==0,"A blocked waiter spent A* budget during its backoff")
	nav.refresh_blocker(goal_block,field.obstacles)
	field.time_elapsed+=1.1
	r.begin_slice()
	r.pending(field,u)
	var woke: bool = not u.path.is_empty()
	expect(woke,"Live navigation topology reopen did not promptly wake the route")
	r.begin_slice()
	var before: int = r.retry_queries
	for i in r.SEARCH_BUDGET+6:
		r.dispatch(field,u,goal,false,true)
	var used: int = r.retry_queries-before
	expect(used<=r.SEARCH_BUDGET and used>0,"Retry stress failed to exercise a bounded A* budget")
	return {"detour":changed,"blocked":reason,"wait_astar":waiting_queries,
		"reopened":woke,"burst_astar":used,"budget":r.SEARCH_BUDGET}