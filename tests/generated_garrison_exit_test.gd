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
	f.paused=true
	_send_x(f,[b,a])
	f.hud.refresh(1.)
	check(f.paused and f.hud.feedback.text=="Exit blocked / 2 still inside" and f.hud.feedback.tooltip_text.contains("2 inside"),
		"The visible command line hid the blocked evacuation behind the occupancy summary")
	var held: bool = a.seated and b.seated and item.garrison.occupants.size()==2
	check(held,
		"Sealed exits should preserve seating and garrison reservations")
	# The same genuine action can produce the same reason again after
	# its first acknowledgment expired.
	f.hud.rts_ack_until=0
	_send_x(f,[b,a])
	f.hud.refresh(1.)
	check(f.hud.feedback.text=="Exit blocked / 2 still inside","A new blocked attempt must renew identical feedback")
	for body in blocked:
		body.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	# Leave exactly one candidate clear. The lower ID must win regardless of
	# the selection direction; the other actor's state remains intact.
	var only: Vector3=preload("res://src/tactical/garrison_exit.gd").pick(f,item,a,[])
	check(only.is_finite(),"No clear placement for partial fixture")
	var narrow := _seal_candidates(f,item,only)
	var b_pos := b.position
	var b_goal := b.move_goal
	var b_path := b.path.duplicate()
	var reserved: Array = f.navigation.by_unit.get(b.tactical_id,[]).duplicate()
	var thin := StaticBody3D.new()
	var thin_shape := CollisionShape3D.new()
	var thin_box := BoxShape3D.new()
	var wall_mid := threshold.lerp(only,.5)
	thin_box.size=Vector3(.065,3.,1.4)
	thin_shape.shape=thin_box
	thin.add_child(thin_shape)
	f.add_child(thin)
	thin.position=wall_mid+Vector3.UP*1.5
	var wall_normal := only-threshold
	thin.rotation.y=atan2(-wall_normal.z,wall_normal.x)
	await physics_frame
	await physics_frame
	_send_x(f,[b,a] if seed==81214 else [a,b])
	var thin_held: bool=a.seated and b.seated
	check(thin_held,"Free endpoints beyond a thin solid must not be used")
	thin.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	_send_x(f,[b,a] if seed==81214 else [a,b])
	var partial: bool = not a.seated and b.seated and item.garrison.occupants.keys()==[b.tactical_id-1]
	f.hud.refresh(1.)
	check(f.hud.feedback.text=="Exit blocked / 1 still inside","Partial exit needs a visible acknowledgment")
	f.hud.select_group([pedestrian])
	f.hud.refresh(1.)
	check(not f.hud.feedback.text.contains("Exit blocked"),"Building acknowledgment leaked to another selection")
	f.hud.select_group([a,b])
	f.hud.refresh(1.)
	check(not f.hud.feedback.tooltip_text.contains("Exit blocked"),"Returning to the selection resurrected an old acknowledgment")
	check(partial and f.feedback=="Exit blocked / 1 still inside",
		"Partial evacuation released the wrong actor or failed to report the waiter")
	check(b.position==b_pos and b.move_goal==b_goal and b.path==b_path
		and b.collision_layer==0 and f.navigation.by_unit.get(b.tactical_id,[])==reserved,
		"Partial failure changed the waiter's route, reservation, position or collision")
	for body: StaticBody3D in narrow:
		body.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	_send_x(f,[b])
	var gap := _gap(a.position,b.position)
	var pedestrian_gap := minf(_gap(a.position,pedestrian.position),_gap(b.position,pedestrian.position))
	check(not a.seated and not b.seated and item.garrison.occupants.is_empty() and f.feedback=="Evacuated / 1 out",
		"Reopened exits should evacuate both existing occupants")
	check(gap>=1.58 and pedestrian_gap>=1.12 and a.collision_layer==2 and b.collision_layer==2,
		"Generated same-door exit overlaps the other occupant or the nearby native body")
	check(a.path.is_empty() and b.path.is_empty() and a.move_goal==a.position and b.move_goal==b.position,
		"Exit inherited stale movement")
	print("GARRISON_EXIT seed=",seed," lot=",chosen," same_door=0 legacy_gap=0 actual_gap=",gap,
		" resident_gap=",pedestrian_gap," closed_wait=",held," thin_wait=",thin_held,
		" partial=",partial," reopened=",not a.seated and not b.seated)
	# Previous pending-entry cancellation and destruction cleanup are independent.
	_place(f,a,threshold+outward*5.)
	check(f.enter_building(chosen,a.tactical_id-1) and not a.seated,"Expected pending entry")
	_send_x(f,[a])
	check(a.shelter<0 and item.garrison.occupants.is_empty(),"X failed to cancel entry before arrival")
	_place(f,a,threshold+outward*5.)
	check(f.enter_building(chosen,a.tactical_id-1),"Expected a booked actor for existing cleanup")
	a.take_hit(a.hp,Vector3.ZERO,false,false)
	check(item.garrison.occupants.is_empty() and a.shelter<0 and a.collision_layer==0,
		"Unavailable-body cleanup left a garrison reservation")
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
func _seal_candidates(f, item: Dictionary, allowed: Vector3) -> Array[StaticBody3D]:
	var bodies: Array[StaticBody3D]=[]
	for door in item.garrison.entrances.size():
		var datum: Vector3=f.doorway_point(item,door)
		var axis: Vector3=datum-item.position
		axis.y=0.
		axis=axis.normalized()
		var right:=Vector3(-axis.z,0.,axis.x)
		for depth in 3:
			for lane in range(-2,3):
				var point:=datum+(axis*depth+right*lane)*1.6
				if _gap(point,allowed)<1.25 or (door==0 and depth==0 and lane==0):
					continue
				var body:=StaticBody3D.new()
				var shape:=CollisionShape3D.new()
				var box:=BoxShape3D.new()
				box.size=Vector3(.65,3.,.65)
				shape.shape=box
				body.add_child(shape)
				f.add_child(body)
				point.y=f.terrain_height_at(point)+1.5
				body.position=point
				bodies.append(body)
	return bodies