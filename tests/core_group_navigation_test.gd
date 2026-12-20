extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GROUP := preload("res://src/tactical/group_navigation.gd")
var errors:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		errors+=1
		printerr(reason)

func run() -> void:
	root.size=Vector2i(1280,720)
	for row in [[81214,"local"],[81213,"huge"]]:
		var f=FIELD.instantiate()
		f.map_seed=row[0]
		f.map_size=row[1]
		f.strategic_region_metadata=""
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		await physics_frame
		var friends: Array=f.units.filter(func(u): return u.team==0 and u.deployed())
		check(friends.size()>=6,"Generated group roster must contain at least six units")
		f.hud.select_group(friends)
		var start: Vector3=friends[0].global_position
		var goal:=start+Vector3(30.,0.,-30.)
		var camera: Camera3D=f.camera
		camera.global_position=goal+Vector3.UP*88.
		camera.look_at(goal,Vector3.FORWARD)
		var point: Vector3=f._ground_at(camera.unproject_position(goal))
		check(point.is_finite(),"Regular battlefield mouse must hit terrain")
		var timer:=Time.get_ticks_usec()
		var planned:=GROUP.plan(f,point)
		var micros:=Time.get_ticks_usec()-timer
		var used := {}
		var first := {}
		for item: Dictionary in planned.accepted:
			var cell: Vector2i=f.navigation.to_cell(item.goal)
			check(not used.has(cell),"Group planner assigned duplicate destination cells")
			used[cell]=true
			first[item.unit]=item.goal
		check(planned.accepted.size()>=6 and planned.route_attempts<=friends.size()*GROUP.MAX_ROUTE_ATTEMPTS,
			"Only a bounded, playable group plan is accepted")
		friends.reverse()
		f.hud.select_group(friends)
		var reordered:=GROUP.plan(f,point)
		var next := {}
		for item: Dictionary in reordered.accepted:
			next[item.unit]=item.goal
		check(first==next,"Selection iteration order changed endpoint assignments")
		right_click(f,camera.unproject_position(goal))
		for unit: TacticalUnit in first:
			check(unit.move_goal==first[unit] and unit.path.back()==first[unit],
				"Actual right click did not commit the planned endpoint")
		var preserved={}
		var preserved_claims := {}
		var denied_kind := "vehicle" if first.keys().any(func(u): return u.kind=="vehicle") else "infantry"
		var formerly := 0
		for unit: TacticalUnit in first:
			if unit.kind==denied_kind:
				preserved[unit]=[unit.path.duplicate(),unit.move_goal]
				preserved_claims[unit]=f.navigation.by_unit.get(unit.tactical_id,[]).duplicate()
				formerly+=1
		var deny_grid: AStarGrid2D=f.navigation.grids[denied_kind]
		var new_goal:=point+Vector3(14.,0.,-12.)
		var middle: Vector2i=f.navigation.to_cell(new_goal)
		for y in range(maxi(0,middle.y-14),mini(deny_grid.region.size.y,middle.y+15)):
			for x in range(maxi(0,middle.x-14),mini(deny_grid.region.size.x,middle.x+15)):
				deny_grid.set_point_solid(Vector2i(x,y),true)
		f.navigation.paths[denied_kind].clear()
		right_click(f,camera.unproject_position(new_goal))
		var replaced := 0
		for unit: TacticalUnit in first:
			if preserved.has(unit):
				check(unit.path==preserved[unit][0] and unit.move_goal==preserved[unit][1]
					and f.navigation.by_unit.get(unit.tactical_id,[])==preserved_claims[unit],
					"A rejected replacement discarded an accepted path or its reservation")
			elif unit.move_goal!=first[unit]:
				replaced+=1
		if denied_kind=="vehicle":
			check(formerly>0 and replaced>0,"Need a real partial success, not an all-or-nothing denial")
			if f.hud.command_clarity:
				var receipt: String=f.hud.command_clarity.visible_receipt(f.selected,Time.get_ticks_msec())
				check(receipt.contains("%d kept route"%formerly) and receipt.contains("%d assigned"%replaced),
					"Real partial rejection did not distinguish retained from accepted routes")
		var snapshot: Dictionary=f.snapshot_field()
		check(snapshot.units.size()==f.units.size(),"Group destinations are not carried in the normal snapshot")
		print("Group navigation seed=",row[0]," units=",friends.size()," accepted=",first.size()," unique=",used.size(),
			" A* attempts=",planned.route_attempts," fallback=",planned.fallbacks," lanes=",planned.lanes,
			" elapsed_usec=",micros," preserved=",formerly," replaced=",replaced)
		f.free()
		await process_frame
	await compare_congested_sector()
	print("Core group navigation failures=",errors)
	quit(int(errors!=0))

func right_click(field, screen: Vector2) -> void:
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_RIGHT
	click.pressed=true
	click.position=screen
	field._unhandled_input(click)
func compare_congested_sector() -> void:
	var f=FIELD.instantiate()
	f.map_seed=81214
	f.map_size="sector"
	f.strategic_region_metadata=""
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	await physics_frame
	var infantry: Array=f.units.filter(func(u):return u.team==0 and u.kind=="infantry" and u.deployed())
	f.hud.select_group(infantry)
	if infantry.size()<6:
		check(false,"Sector does not have its expected group")
		f.free()
		return
	var target := Vector3(27.,0.,f.battlefield_half-3.)
	var nav=f.navigation
	var baseline := {}
	var baseline_plans := 0
	var start := Time.get_ticks_usec()
	var width:=ceili(sqrt(float(infantry.size())))
	var route: Array[Vector3]=nav.route(infantry[0].global_position,target,"infantry",0,1)
	var limit: float=nav.corridor_width(route,"infantry")
	var compressed:=limit>0. and limit<float(width)*3.0
	var count := maxi(2,mini(width,floori(limit/3.5))) if compressed else width
	for i in infantry.size():
		var spacing := 3.5 if compressed else 5.
		var goal := target+Vector3(float(i%count)*spacing-float(count-1)*spacing*.5,
			0.,floorf(float(i)/count)*spacing)
		goal.x=clampf(goal.x,2.-f.battlefield_half,f.battlefield_half-2.)
		goal.z=clampf(goal.z,2.-f.battlefield_half,f.battlefield_half-2.)
		var path: Array[Vector3]=nav.route(infantry[i].global_position,goal,"infantry",i%count,count)
		var cell: Vector2i=nav.to_cell(goal)
		if not nav.grids.infantry.is_point_solid(cell) and (not path.is_empty() or nav.to_cell(infantry[i].position)==cell):
			path.append(goal)
		if not path.is_empty():
			baseline_plans+=1
			baseline[nav.to_cell(path.back())]=true
	var old_us := Time.get_ticks_usec()-start
	nav.paths.infantry.clear()
	start=Time.get_ticks_usec()
	var plan:=GROUP.plan(f,target)
	var new_us:=Time.get_ticks_usec()-start
	var used := {}
	for item: Dictionary in plan.accepted:
		used[nav.to_cell(item.goal)]=true
	check(baseline_plans>=6 and baseline.size()<baseline_plans
			and used.size()==plan.accepted.size() and used.size()>baseline.size(),
		"The congested sector comparison did not improve unique actual endpoints")
	print("Generated congested sector: stock ",baseline.size(),"/",baseline_plans,
		" unique, new ",used.size(),"/",plan.accepted.size()," unique; timings ",old_us,"/",new_us," us")
	var cam: Camera3D=f.camera
	cam.global_position=target+Vector3.UP*100.
	cam.look_at(target,Vector3.FORWARD)
	right_click(f,cam.unproject_position(target))
	var begins := {}
	for body: TacticalUnit in infantry:
		begins[body]=[body.position,body.move_goal]
	f.paused=false
	for tick in 100:
		await physics_frame
		f._step_field(1./60.)
	var progressing := 0
	for body: TacticalUnit in infantry:
		var prior: Array=begins[body]
		var origin: Vector3=prior[0]
		var destination: Vector3=prior[1]
		if body.position.distance_to(destination)<origin.distance_to(destination)-1.:
			progressing+=1
	check(progressing>=floori(infantry.size()*.6),"Normal live group orders did not progress the majority of the congestion fixture")
	print("Generated congested sector actual movement: ",progressing,"/",infantry.size()," gained at least 1m toward the endpoint")
	f.free()
	await process_frame
