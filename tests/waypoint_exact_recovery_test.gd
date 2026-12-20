extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GROUP := preload("res://src/tactical/group_navigation.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("WAYPOINT ", label)
		failures += 1

func click(f, screen: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.position = screen
	e.pressed = true
	f._unhandled_input(e)

func run() -> void:
	for seed_id: int in [81210,81213]:
		root.size = Vector2i(1280,720)
		var f = FIELD.instantiate()
		f.map_seed = seed_id
		f.map_biome = "forest" if seed_id==81213 else "temperate"
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		await physics_frame
		var u: TacticalUnit = f.units.filter(func(a): return a.team==0 and a.kind=="infantry" and a.deployed())[0]
		var nav = f.navigation
		u.stance = 0
		f.hud.select_group([u])
		f.direct.focused = true
		f.paused = false
		f.attack_move_enabled = seed_id==81213
		var start := u.position
		f.camera.global_position = start+Vector3.UP*55.
		f.camera.look_at(start,Vector3.FORWARD)
		var screen := Vector2.INF
		for offset: Vector3 in [Vector3(24,0,0),Vector3(0,0,20),Vector3(16,0,-12),Vector3(-16,0,-12),Vector3(-24,0,0)]:
			var p := start+offset
			p.y = f.terrain_height_at(p)
			var s: Vector2 = f.camera.unproject_position(p)
			var hit: Vector3 = f._ground_at(s)
			if hit.is_finite() and GROUP.plan(f,hit).accepted.size()==1:
				screen = s
				break
		if not screen.is_finite():
			check(false,"no ordinary click on seed %s" % seed_id)
			f.free()
			continue
		click(f,screen)
		var goal := u.move_goal
		var serial := u.movement_serial
		check(goal==u.intent and u.path.size()>0 and u.attack_move==(seed_id==81213),"ordinary order not installed")
		var grid: AStarGrid2D = nav.grids.infantry
		var cell: Vector2i = nav.to_cell(goal)
		var obstruction := {"position":nav.to_world(cell),"radius":3.0,"destroyed":false}
		f.obstacles.append(obstruction)
		nav.refresh_blocker(obstruction,f.obstacles)
		check(grid.is_point_solid(cell),"obstruction failed to block exact goal")
		var snapped: Array[Vector3] = nav.route(u.position,goal,u.kind)
		check(not snapped.is_empty() and nav.to_cell(snapped.back())!=cell,"missing snapped-route witness")
		var route := u.path.duplicate()
		var claim: Dictionary = nav.reservations.duplicate()
		var queries: int = nav.native_path_queries
		# Seed the existing stall clock to make the recovery branch deterministic.
		# The order, live grid rebuild and pawn tick below are production paths.
		u.stuck_seconds = 2.1
		u.last_position = u.position
		u.tick(1./60.,f.units,grid,f.obstacles,f.battlefield_half,f,f.neighborhood)
		var retained: bool = u.path==route and nav.reservations==claim
		print("WAYPOINT blocked seed=",seed_id," retained=",retained," route_end=",nav.to_cell(u.path.back())," goal=",cell)
		check(queries==nav.native_path_queries,"blocked goal spent an unnecessary A* query")
		check(retained and u.move_goal==goal and u.movement_serial==serial and u.replan_cooldown>0.,"blocked recovery rewrote the order or claims")
		obstruction.destroyed = true
		nav.refresh_blocker(obstruction,f.obstacles)
		check(not grid.is_point_solid(cell),"reopening did not clear goal")
		# Emulate the next eligible recovery pulse, without changing ownership.
		u.replan_cooldown = 0.
		u.stuck_seconds = 2.1
		u.last_position = u.position
		u.tick(1./60.,f.units,grid,f.obstacles,f.battlefield_half,f,f.neighborhood)
		check(u.path.back().is_equal_approx(goal) and u.movement_serial==serial and nav.by_unit.has(u.tactical_id),"reopened recovery missed original exact waypoint")
		for _frame in 480:
			await physics_frame
			u.tick(1./60.,f.units,grid,f.obstacles,f.battlefield_half,f,f.neighborhood)
			if Vector2(u.position.x-goal.x,u.position.z-goal.z).length()<u.arrival_tolerance:
				break
		var gap := Vector2(u.position.x-goal.x,u.position.z-goal.z).length()
		print("WAYPOINT reopened seed=",seed_id," gap=",gap)
		check(gap<u.arrival_tolerance,"pawn did not reach reopened goal")
		var here := u.position
		var local_goal := here.lerp(nav.to_world(nav.to_cell(here)),.35)
		var local_route: Array[Vector3] = f.replan_ground_order(here,local_goal,u.kind,u.tactical_id,0)
		check(local_route.size()==1 and local_route[0]==local_goal,"valid same-cell recovery discarded exact waypoint")
		f.hud.stop_units()
		var stop_pos := u.position
		for _frame in 20:
			await physics_frame
			u.tick(1./60.,f.units,grid,f.obstacles,f.battlefield_half,f,f.neighborhood)
		check(u.path.is_empty() and u.position==stop_pos and not nav.by_unit.has(u.tactical_id),"Stop allowed movement or claims to resume")
		f.free()
		await process_frame
	print("WAYPOINT errors=",failures)
	quit(int(failures!=0))