extends SceneTree

var failures := 0

func check(ok: bool, context: String) -> void:
	if not ok:
		push_error(context)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	root.add_child(f)
	var a: TacticalUnit = f.units[0]
	var b: TacticalUnit = f.units[1]
	var c: TacticalUnit = f.units[2]
	var index = preload("res://src/tactical/field_neighborhood.gd").new()
	var blocker := {"position":Vector3.ZERO,"radius":3.0,"destroyed":false}
	var objects := [blocker]
	index.index_obstacles(objects)
	a.position = Vector3(-9,0,0)
	b.position = Vector3(9,0,0)
	c.position = Vector3(-11,0,0)
	index.rebuild([a,b,c])
	a.vicinity = index
	check(index.candidates(a.position,20,index.threats).has(b),"acquisition across cells")
	check(not a._clear_line(b,objects),"sight blocker")
	b.position.z = 12
	check(a._clear_line(b,objects),"moving target")
	b.position.z = 0
	blocker.destroyed = true
	check(a._clear_line(b,objects),"destroyed blocker in cached pair")
	blocker.destroyed = false
	b.position.x = 65
	index.rebuild([a,b,c])
	check(not index.candidates(a.position,20,index.threats).has(b),"target leaves cells")
	b.position.x = 9
	index.rebuild([a,b,c])
	a.scan_wait = 0
	a.tracked = null
	a.move_goal = a.position
	a.tick(1.0/60,[a,b,c],f.navigation.grids.infantry,objects,f.battlefield_half,f,index)
	check(not a.tracked,"no targeting through obstacle")
	blocker.destroyed = true
	a.scan_wait = 0
	a.tick(1.0/60,[a,b,c],f.navigation.grids.infantry,objects,f.battlefield_half,f,index)
	check(a.tracked==b and a.shots_fired==1,"acquire after collapse")
	f.tactics.coordinate(f)
	var squad := Vector2i(0,a.kit.squad)
	check(f.tactics.plans[squad].lead==a and f.tactics.plans[squad].threat==b,"shared contact")
	a.take_hit(500,Vector3.ZERO,false)
	f.tactics.coordinate(f)
	check(f.tactics.plans[squad].lead==c,"replace leader")
	var cohort: int = f.tactics.cohort
	for i in 4:
		f.tactics.advance(f)
	check(f.tactics.cohort==cohort,"decision rotation")
	var nav = preload("res://src/tactical/tactical_navigation.gd").new()
	blocker.destroyed = false
	var overlap := {"position":Vector3(4,0,0),"radius":3.0}
	objects.append(overlap)
	nav.setup(objects,120,f.catalog.units)
	var start := Vector3(-100,0,0)
	var end := -start
	var route: Array[Vector3] = nav.route(start,end)
	var original := route.duplicate()
	route.clear()
	check(nav.route(start,end)==original and nav.path_hits==1,"cached plan immutable")
	check(original.size()>nav.reservation_horizon,"long route fixture")
	check(nav.reserve_route(1,original,4,0).back()==original.back(),"destination retained")
	nav.reserve_route(2,original,4,0)
	nav.release_unit(1)
	check(not nav.reservations.values().has(1) and nav.reservations.values().has(2),"claim ownership")
	nav.cleanup_reservations(500)
	check(nav.reservations.is_empty(),"claim expiry")
	blocker.destroyed = true
	nav.remove_blocker(blocker,objects)
	check(nav.paths.infantry.is_empty(),"cache invalidation")
	var reference = preload("res://src/tactical/tactical_navigation.gd").new()
	reference.setup(objects,120,f.catalog.units)
	for kind in f.catalog.units:
		for x in nav.grid_size:
			for y in nav.grid_size:
				var cell := Vector2i(x,y)
				check(nav.grids[kind].is_point_solid(cell)==reference.grids[kind].is_point_solid(cell),"local clearance rebuild")
	for i in 130:
		f.show_tracer(start,end,i%2)
	check(f.tracers.size()==96,"bounded effects")
	f._clean_tracers(1)
	check(f.tracers.is_empty() and f.tracer_pool.size()==96,"reclaim effects")
	f.free()
	if failures==0:
		print("Scaling tests passed.")
	quit(int(failures>0))
