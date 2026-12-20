extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		errors+=1
		printerr(why)

func run() -> void:
	root.size = Vector2i(1280,720)
	for seed: int in [81214,81213]:
		var f = FIELD.instantiate()
		f.map_seed = seed
		f.map_size = "local"
		f.strategic_region_metadata = ""
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		await physics_frame
		var u: TacticalUnit = f.units.filter(func(row): return row.team==1 and row.kind=="infantry")[0]
		var nav = f.navigation
		var service = f.tactics.recovery
		var grid: AStarGrid2D = nav.grids.infantry
		var start: Vector3 = u.position
		var source: Vector2i = nav.to_cell(start)
		var goal := Vector3.INF
		for offset in [Vector2i(0,9),Vector2i(0,-9),Vector2i(9,0),Vector2i(-9,0),Vector2i(7,7),Vector2i(-7,-7)]:
			var cell: Vector2i = source+offset
			if grid.region.has_point(cell) and not grid.is_point_solid(cell):
				var candidate: Vector3 = nav.to_world(cell)
				if nav.route(start,candidate,"infantry").size()>=7:
					goal = candidate
					break
		check(goal.is_finite(),"Need a genuinely walkable generated navigation route")
		if not goal.is_finite():
			f.queue_free()
			continue
		service.dispatch(f,u,goal,true,false)
		check(u.path.size()>=7 and u.auto_route.reason=="active","Expected owned route on generated map")
		var old_path := u.path.duplicate()
		var changed: Dictionary = {"position":u.path[2],"radius":2.5}
		nav.refresh_blocker(changed,f.obstacles+[changed])
		service.begin_slice()
		check(service.pending(f,u),"Blocked waypoint was not detected during lookahead")
		check(u.auto_route.reason=="active" and u.path!=old_path,"Unit did not find an alternative route")
		for p in u.path:
			check(not grid.is_point_solid(nav.to_cell(p)),"Alternate route crossed a newly closed grid cell")
		nav.refresh_blocker(changed,f.obstacles)
		# All cells adjacent to the destination are blocked by this new footprint.
		var sealed: Dictionary = {"position":goal,"radius":9.}
		nav.refresh_blocker(sealed,f.obstacles+[sealed])
		# Mark motion stalled to exercise the normal recovery path for a
		# blockage beyond three waypoints, without teleporting a character.
		u.stuck_seconds = 2.1
		service.pending(f,u)
		check(u.auto_route.reason=="goal_blocked" and u.path.is_empty()
			and not nav.by_unit.has(u.tactical_id),"Blocked route must park and release only its own claim")
		var before: int = service.queries
		for i in 8:
			f.time_elapsed+=.1
			service.begin_slice()
			service.pending(f,u)
		check(service.queries==before and service.reasons.goal_blocked==1,"Waiter queried or retried in a backoff interval")
		f.time_elapsed = 2.5
		service.pending(f,u)
		check(u.auto_route.failures==2 and u.auto_route.next>=6.5,"Backoff failed to grow after repeat closure")
		# Verify cooldown survives a real runtime snapshot, not a test-only structure.
		var snap: Dictionary = JSON.parse_string(JSON.stringify(f.snapshot_field()))
		f.restore_field(snap)
		check(u.auto_route.reason=="goal_blocked" and u.auto_route.failures==2
			and is_equal_approx(u.auto_route.next,float(snap.elapsed)+float(snap.units[u.tactical_id-1].auto_route[4])),
			"Runtime snapshot lost route ownership or retry deadlines")
		var supported_revision := nav.get("revision") is int
		nav.refresh_blocker(sealed,f.obstacles)
		f.time_elapsed+=1.2
		service.begin_slice()
		service.pending(f,u)
		check(not supported_revision or u.auto_route.reason=="active","Reopened topology did not wake the waiter ahead of its deadline")
		if u.auto_route.reason!="active":
			# Navigation without revision metadata still reaches the same route at the next ordinary retry.
			f.time_elapsed = u.auto_route.next
			service.begin_slice()
			service.pending(f,u)
		check(u.auto_route.reason=="active" and not u.path.is_empty(),"Reopened goal did not resume a valid route")
		var reopened_route := u.path.duplicate()
		service.begin_slice()
		service.dispatch(f,u,goal,true,true)
		check(u.path==reopened_route,"Repeated route recovery was not deterministic")
		# Stress an overloaded decision slice. Nine extra recovery calls cannot
		# spend beyond the central A* budget even with a cacheable route.
		service.begin_slice()
		var burst_before: int = service.retry_queries
		for i in service.SEARCH_BUDGET+9:
			service.dispatch(f,u,goal,true,true)
		var consumed: int = service.retry_queries-burst_before
		check(consumed==service.SEARCH_BUDGET,"Recovery exceeded its per-decision query budget")
		# A locally blocked goal can yield a bounded adjacent substitute, but a
		# substitute does not mark the original route complete.
		var small: Dictionary = {"position":goal,"radius":0.25}
		nav.refresh_blocker(small,f.obstacles+[small])
		u.auto_route.failures = 2
		service.begin_slice()
		service.dispatch(f,u,goal,true,true)
		check(u.auto_route.reason=="nearby" and u.auto_route.goal==goal
			and not u.path.is_empty() and nav.to_cell(u.path.back())!=nav.to_cell(goal),
			"A nearby open substitute was not distinguished from the real goal")
		nav.refresh_blocker(small,f.obstacles)
		var manual: TacticalUnit = f.units.filter(func(row): return row.team==0 and row.kind=="infantry")[0]
		var waypoint: Vector3 = manual.position+Vector3(10.,0.,10.)
		manual.autonomy = 2
		manual.intent = waypoint
		manual.order_move([waypoint],false)
		var direct_path := manual.path.duplicate()
		manual.stuck_seconds = 3.
		for i in 4:
			f.tactics.advance(f)
		check(manual.path==direct_path and manual.auto_route.is_empty() and manual.intent==waypoint,
			"Recovery acquired an explicit player order")
		print("AUTO_RECOVERY seed=",seed," reasons=",service.reasons," burst_queries=",consumed)
		f.queue_free()
		await process_frame
	print("CORE_AUTONOMOUS_RECOVERY errors=",errors)
	quit(int(errors>0))