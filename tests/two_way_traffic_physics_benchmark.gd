extends SceneTree
## Controlled same-team traffic only, using the live Quick Battle bodies.
const BATTLE := preload("res://scenes/tactical/rts_demo.tscn")
const SEED := 81214
const STEPS := 600
const DT := 1./60.
const LANES := 4
const DOOR_HALF := 1.25
var faults := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		faults+=1
		printerr(message)

func _run() -> void:
	root.size=Vector2i(1280,720)
	var narrow: Dictionary = await _run_case(true,SEED)
	var crosscheck: Dictionary = await _run_case(true,81213)
	var open: Dictionary = await _run_case(false,SEED)
	print("TRAFFIC_PHYSICS ",JSON.stringify(narrow))
	print("TRAFFIC_PHYSICS ",JSON.stringify(crosscheck))
	print("TRAFFIC_PHYSICS ",JSON.stringify(open))
	_check(int(narrow.get("arrived",0))==8,"All soldiers must physically arrive through the known two-way passage")
	_check(int(crosscheck.get("arrived",0))==8 and int(crosscheck.get("crossed_outside",0))==0,"Independent generated seed did not finish inside the passage")
	_check(int(open.get("arrived",0))>=6,"Open control failed to move normally")
	_check(int(narrow.get("crossed_outside",0))==0,"Narrow test was bypassed outside the passage")
	_check(bool(open.get("replacement_applied",false)),"An explicit replacement did not move toward its new goal")
	print("TWO_WAY_TRAFFIC errors=",faults)
	quit(int(faults!=0))

func _find_patch(f) -> Vector3:
	var nav = f.navigation
	var grid: AStarGrid2D = nav.grids.infantry
	var near: Vector2i = nav.to_cell(f.blue_spawn)
	for radius in range(1,20):
		for dz in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				if maxi(absi(dx),absi(dz))!=radius:
					continue
				var start: Vector2i=near+Vector2i(dx,dz)
				if not grid.region.has_point(start-Vector2i(3,5)) or not grid.region.has_point(start+Vector2i(3,5)):
					continue
				var bad := false
				for dz2 in range(-5,6):
					for dx2 in range(-2,3):
						var cell: Vector2i = start+Vector2i(dx2,dz2)
						if grid.is_point_solid(cell):
							bad = true
							break
					if bad:
						break
				if bad:
					continue
				var world: Vector3 = nav.to_world(start)
				var middle: float = f.terrain_height_at(world)
				for delta in [Vector3(-6,0,-14),Vector3(6,0,-14),Vector3(-6,0,14),Vector3(6,0,14)]:
					if absf(f.terrain_height_at(world+delta)-middle)>.65:
						bad = true
				if not bad:
					world.y=middle
					return world
	return Vector3.INF

func _rail(field, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer=1
	body.collision_mask=2
	var shape := BoxShape3D.new()
	shape.size=Vector3(.5,4.,14.)
	var collision := CollisionShape3D.new()
	collision.shape=shape
	body.add_child(collision)
	field.add_child(body)
	body.position=at+Vector3.UP

func _run_case(narrow: bool, seed: int) -> Dictionary:
	var f = BATTLE.instantiate()
	f.map_seed=seed
	f.map_size="local"
	f.strategic_region_metadata=""
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	var middle: Vector3 = _find_patch(f)
	var units: Array = f.units.filter(func(u): return u.kind=="infantry" and u.team==0 and u.deployed()).slice(0,LANES*2)
	_check(middle.is_finite() and units.size()==LANES*2,"No generated flat approach or actors")
	if not middle.is_finite() or units.size()!=LANES*2:
		f.queue_free()
		return {}
	var synthetic_obstacles: Array = []
	if narrow:
		for side: float in [-1.,1.]:
			_rail(f,middle+Vector3.RIGHT*side*(DOOR_HALF+.25))
			for z in range(-4,5,2):
				synthetic_obstacles.append({"position":middle+Vector3(4.*side,0.,z),"radius":1.8})
		for item: Dictionary in synthetic_obstacles:
			f.navigation.refresh_blocker(item,f.obstacles+synthetic_obstacles)
	for u: TacticalUnit in f.units:
		if not units.has(u):
			u.exited=true
			u.collision_layer=0
			u.collision_mask=0
	var initial := {}
	var goals := {}
	var last := {}
	var longest := {}
	var current := {}
	var arrived := {}
	var crossings := {}
	var outside := 0
	for i in units.size():
		var u: TacticalUnit = units[i]
		var forward: float = -1. if i<LANES else 1.
		var rank: int = i%LANES
		var x: float = forward*(.27 if narrow else 3.5)
		var begin := middle+Vector3(x,0.,forward*(-8.-float(rank)*2.))
		begin.y=f.terrain_height_at(begin)+.08
		var goal := middle+Vector3(x,0.,forward*(12.+float(LANES-1-rank)*2.))
		goal.y=f.terrain_height_at(goal)+.08
		u.position=begin
		u.last_position=begin
		u.autonomy=0
		u.stance=0
		u.vicinity=null # Always ask native collision to sweep the fixture rails.
		u.intent=goal
		u.order_move([goal],false)
		initial[u]=begin
		goals[u]=goal
		last[u]=begin
		longest[u]=0
		current[u]=0
	f.paused=false
	await physics_frame
	for step in STEPS:
		await physics_frame
		f._step_field(DT)
		if narrow and "--traffic-trace" in OS.get_cmdline_user_args() and step in [70,110,180,300,570]:
			print("TRACE ",step," ", units.map(func(u): return [str((u.position-middle).snapped(Vector3.ONE*.01)),snappedf(u.traffic_hold,.01),snappedf(u.traffic_lane,.01),str(u.traffic_axis.snapped(Vector3.ONE*.01))]))
		for u: TacticalUnit in units:
			var p: Vector3 = u.position
			var prior: Vector3 = last[u]
			var goal: Vector3 = goals[u]
			if not crossings.has(u) and ((p.z>=middle.z)!=(initial[u].z>=middle.z)):
				crossings[u]=step
				if narrow and absf(p.x-middle.x)>DOOR_HALF+.05:
					outside+=1
			if not arrived.has(u):
				if Vector2(p.x-goal.x,p.z-goal.z).length()<=u.arrival_tolerance+.18:
					arrived[u]=step
				elif Vector2(p.x-prior.x,p.z-prior.z).length()<.015:
					current[u]=int(current[u])+1
					longest[u]=maxi(longest[u],current[u])
				else:
					current[u]=0
			last[u]=p
	var direction_totals := [0.,0.]
	var direction_arrived := [0,0]
	for i in units.size():
		var u: TacticalUnit = units[i]
		var sign_z: float = -1. if i<LANES else 1.
		direction_totals[int(i>=LANES)]+=sign_z*(u.position.z-initial[u].z)
		direction_arrived[int(i>=LANES)]+=int(arrived.has(u))
	var metrics := {"kind":"narrow" if narrow else "open","seed":seed,"seconds":STEPS*DT,
		"center":str(middle),"arrived":arrived.size(),"cohort_arrivals":direction_arrived,
		"crossed":crossings.size(),"crossed_outside":outside,"max_stall_ticks":longest.values().max(),
		"cohort_progress_m":[snappedf(direction_totals[0],.01),snappedf(direction_totals[1],.01)]}
	if not narrow:
		var first: TacticalUnit = units[0]
		var in_flight := first.position+Vector3.FORWARD*14.
		in_flight.y=f.terrain_height_at(in_flight)+.08
		first.intent=in_flight
		first.order_move([in_flight],false)
		for step in 16:
			await physics_frame
			f._step_field(DT)
		var prior: Vector3 = first.position
		var started := first.path_index<first.path.size() and prior.distance_to(in_flight)>4.
		var next := prior+Vector3.LEFT*6.
		next.y=f.terrain_height_at(next)+.08
		first.intent=next
		first.order_move([next],false)
		for step in 110:
			await physics_frame
			f._step_field(DT)
		metrics.replacement_applied = started and first.move_goal==next and first.intent==next and first.position.x<prior.x-2.
	f.queue_free()
	await process_frame
	return metrics