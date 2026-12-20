extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var faults := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		faults+=1
		printerr(message)

func run() -> void:
	root.size=Vector2i(1280,720)
	for seed: int in [81214,81213]:
		await witness(seed)
	print("GARRISON_EXIT errors=",faults)
	quit(int(faults!=0))

func witness(seed: int) -> void:
	var f = FIELD.instantiate()
	f.map_seed=seed
	f.map_size="local"
	f.strategic_region_metadata=""
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	await physics_frame
	var chosen := -1
	var item: Dictionary = {}
	for i in f.obstacles.size():
		var candidate: Dictionary = f.obstacles[i]
		if candidate.has("garrison") and candidate.garrison.capacity>=2 and candidate.garrison.entrances.size()>=2:
			var p: Vector3=f.doorway_point(candidate,0)
			if absf(p.x)<f.battlefield_half-20. and absf(p.z)<f.battlefield_half-20. 					and preload("res://src/tactical/entry_zone.gd").clear(f,p,"infantry"):
				item=candidate
				chosen=i
				break
	check(chosen>=0,"Need a real generated building garrison")
	if chosen<0:
		f.queue_free()
		return
	var units: Array=f.units.filter(func(u): return u.team==0 and u.kind=="infantry").slice(0,3)
	var threshold: Vector3 = f.doorway_point(item,0)
	var outward: Vector3=threshold-item.position
	outward.y=0.
	outward=outward.normalized()
	for u: TacticalUnit in f.units:
		if not units.has(u):
			u.exited=true
			u.collision_layer=0
			u.collision_mask=0
	var a: TacticalUnit=units[0]
	var b: TacticalUnit=units[1]
	var pedestrian: TacticalUnit=units[2]
	_place(f,pedestrian,threshold+outward*25.)
	for u: TacticalUnit in [a,b]:
		_place(f,u,threshold+outward*5.)
		u.stance=0
		u.autonomy=0
		check(f.enter_building(chosen,u.tactical_id-1),"Native garrison order could not reserve arrival")
		f.paused=false
		for tick in 150:
			if u.seated:
				break
			await physics_frame
			f._step_field(1./60.)
		check(u.seated and u.doorway==0,"Regular field physics failed to seat same-door witness")
	# Existing real friendly body centered on the legacy shared exit point.
	_place(f,pedestrian,threshold)
	await physics_frame
	await physics_frame
	var blocked: Array[StaticBody3D] = []
	for door in item.garrison.entrances.size():
		var point: Vector3=f.doorway_point(item,door)
		var body:=StaticBody3D.new()
		var shape:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=Vector3(13.,3.,13.)
		shape.shape=box
		body.add_child(shape)
		f.add_child(body)
		body.position=point+Vector3.UP*1.5
		blocked.append(body)
	await physics_frame
	await physics_frame
	_send_x(f,[b,a])
	var held: bool = a.seated and b.seated and item.garrison.occupants.size()==2
	check(held,
		"Sealed exits should preserve seating and garrison reservations")
	for body in blocked:
		body.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	_send_x(f,[b,a])
	var gap := _gap(a.position,b.position)
	var pedestrian_gap := minf(_gap(a.position,pedestrian.position),_gap(b.position,pedestrian.position))
	check(not a.seated and not b.seated and item.garrison.occupants.is_empty(),
		"Reopened exits should evacuate both existing occupants")
	check(gap>=1.58 and pedestrian_gap>=1.12 and a.collision_layer==2 and b.collision_layer==2,
		"Generated same-door exit overlaps the other occupant or the nearby native body")
	check(a.path.is_empty() and b.path.is_empty() and a.move_goal==a.position and b.move_goal==b.position,
		"Exit inherited stale movement")
	print("GARRISON_EXIT seed=",seed," lot=",chosen," same_door=0 legacy_gap=0 actual_gap=",gap,
		" resident_gap=",pedestrian_gap," closed_wait=",held," reopened=",not a.seated and not b.seated)
	f.queue_free()
	await process_frame

func _place(f,u: TacticalUnit,p: Vector3) -> void:
	p.y=f.terrain_height_at(p)+.08
	u.position=p
	u.move_goal=p
	u.last_position=p

func _send_x(f, units: Array) -> void:
	f.hud.select_group(units)
	var e:=InputEventKey.new()
	e.keycode=KEY_X
	e.pressed=true
	f._unhandled_input(e)

func _gap(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()