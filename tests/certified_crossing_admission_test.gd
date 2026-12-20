extends "res://tests/two_way_traffic_physics_benchmark.gd"
const Registry := preload("res://src/tactical/crossing_admission.gd")
const SITE := &"native_fixture"

func _run() -> void:
	root.size=Vector2i(1280,720)
	for seed: int in [81214,81213]:
		await _cross(seed)
	print("CERTIFIED_CROSSING errors=",faults)
	quit(int(faults!=0))

func _cross(seed: int) -> void:
	var f = BATTLE.instantiate()
	f.map_seed=seed
	f.map_size="local"
	f.strategic_region_metadata=""
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	_check(f.crossing_admission==null,"Ordinary fields must not infer crossing zones")
	var middle: Vector3 = _find_patch(f)
	var units: Array = f.units.filter(func(u): return u.kind=="infantry" and u.team==0 and u.deployed()).slice(0,6)
	_check(middle.is_finite() and units.size()==6,"No actual generated staging area")
	if not middle.is_finite() or units.size()!=6:
		f.queue_free()
		return
	f.crossing_admission=Registry.new()
	var registry = f.crossing_admission
	_check(not registry.register(&"uncertified_wide",middle,Vector3.BACK,7.,1.7),"Wide unverified zone must not register")
	_check(registry.register(SITE,middle,Vector3.BACK,7.,.86),"Valid fixture geometry was rejected")
	_rail(f,middle+Vector3.RIGHT*1.11)
	_rail(f,middle+Vector3.LEFT*1.11)
	for u: TacticalUnit in f.units:
		if not units.has(u):
			u.exited=true
			u.collision_layer=0
			u.collision_mask=0
		else:
			u.autonomy=0
			u.stance=0
	var endpoints := {}
	for i in 4:
		var u: TacticalUnit = units[i]
		var direction: float = 1. if i%2==0 else -1.
		var lane: float = -5.-2.0*float(i/2)
		var origin := middle+Vector3(lane,0.,-direction*11.)
		var entry := middle+Vector3(0.,0.,-direction*10.5)
		var exit := middle+Vector3(0.,0.,direction*11.)
		var goal := middle+Vector3(6.+float(i/2)*2.,0.,direction*15.)
		_place(f,u,origin)
		u.intent=goal
		u.order_move([entry,middle,exit,goal],false)
		_check(registry.request(SITE,u),"Ordered staged actor failed to enqueue")
		endpoints[u]=goal
	# Queued request must not acquire stale authority after new player input.
	var replaced: TacticalUnit = units[4]
	_place(f,replaced,middle+Vector3(-8.,0.,-13.5))
	var rejected_goal := middle+Vector3(8.,0.,13.5)
	replaced.order_move([rejected_goal],false)
	_check(registry.request(SITE,replaced),"Failed to queue replacement witness")
	var changed := replaced.position+Vector3.LEFT*4.
	replaced.intent=changed
	replaced.order_move([changed],false)
	# Unregistered occupant is never moved by the service, but prevents grant.
	var blocker: TacticalUnit = units[5]
	_place(f,blocker,middle)
	blocker.order_move([blocker.position],false)
	f.paused=false
	for tick in 30:
		await physics_frame
		f._step_field(DT)
	_check(registry.admissions==0 and registry.owner(SITE)==0,"Admission ignored existing unregistered occupant")
	_check(replaced.position.x<(middle.x-8.4) and replaced.move_goal==changed and replaced.crossing_admission==null,
		"Old request overrode the latest manually ordered movement")
	# Release the manually held space using native movement, not teleport.
	blocker.order_move([middle+Vector3(0.,0.,10.),middle+Vector3(10.,0.,12.)],false)
	registry.set_open(SITE,false)
	for tick in 260:
		await physics_frame
		f._step_field(DT)
	_check(not registry._inside(registry.zones[SITE],blocker.position) and registry.admissions==0,
		"Closed zone must park requests after the unregistered occupant clears")
	registry.set_open(SITE,true)
	var active := []
	var seen := {}
	var max_inside := 0
	var bad_owner := 0
	var arrivals := 0
	for step in 1920:
		await physics_frame
		f._step_field(DT)
		var owner: int=registry.owner(SITE)
		if owner!=0 and not seen.has(owner):
			seen[owner]=true
			active.append(owner)
		var crossing := 0
		arrivals=0
		for u: TacticalUnit in endpoints:
			if absf(u.position.z-middle.z)<6.9 and absf(u.position.x-middle.x)<1.2:
				crossing+=1
				bad_owner+=int(owner!=u.tactical_id)
			var finish: Vector3=endpoints[u]
			arrivals+=int(Vector2(u.position.x-finish.x,u.position.z-finish.z).length()<=2.1)
		max_inside=maxi(max_inside,crossing)
		if arrivals==4:
			break
	_check(active==[units[0].tactical_id,units[1].tactical_id,units[2].tactical_id,units[3].tactical_id],
		"Fair FIFO alternating grants failed or stuck: %s" % [active])
	_check(arrivals==4 and max_inside==1 and bad_owner==0,"Native staging did not deliver an exclusive crossing")
	print("CERTIFIED_CROSSING seed=",seed," arrivals=",arrivals," grants=",active,
		" max_inside=",max_inside," non_owner_inside=",bad_owner," wait_steps=",registry.wait_steps)
	f.queue_free()
	await process_frame

func _place(f, u: TacticalUnit, p: Vector3) -> void:
	p.y=f.terrain_height_at(p)+.08
	u.position=p
	u.last_position=p
	u.move_goal=p