extends SceneTree
## Times only real FieldVisual calls, not render/FPS or battle simulation.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ACTORS := 300
const SEED := 81210
const DT := 1./60.
const ROUNDS := 10
const TICKS := 48

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var field=FIELD.instantiate()
	field.map_size="small"
	field.map_seed=SEED
	field.strategic_region_metadata=""
	field.unit_limit=ACTORS+45
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	for i in range(field.units.size(),ACTORS+45):
		field._spawn_unit(i%2,"infantry",Vector3.ZERO)
	var units: Array[TacticalUnit]=[]
	for u: TacticalUnit in field.units:
		if u.kind=="infantry" and u.presentation and u.presentation.motion:
			units.append(u)
		if units.size()==ACTORS:
			break
	if units.size()!=ACTORS:
		printerr("Detailed benchmark requires ",ACTORS," real model instances; found ",units.size())
		field.free()
		quit(2)
		return
	field.camera.global_position=Vector3(0.,3.,0.)
	field.camera.make_current()
	for i in units.size():
		var u:=units[i]
		u.position=Vector3(float(i%18)*1.1,0.,-float(i/18)*2.3)
		u.presentation.player.active=true
	# Prime real animations and IK before measuring frozen and moving batches.
	for tick in 12:
		for i in units.size():
			units[i].presentation.advance(Vector3.FORWARD*1.7,DT)
	for i in units.size():
		units[i].presentation.player.active=i<80
	var active: Array[int]=[]
	var hidden: Array[int]=[]
	for round_index in ROUNDS:
		var started:=Time.get_ticks_usec()
		for tick in TICKS:
			for i in 80:
				var speed:=1.7 if tick%24<12 else 4.2
				units[i].presentation.advance(Vector3.FORWARD*speed,DT)
		active.append(Time.get_ticks_usec()-started)
		started=Time.get_ticks_usec()
		for tick in TICKS:
			for i in range(80,ACTORS):
				units[i].presentation.advance(Vector3.ZERO,DT)
		hidden.append(Time.get_ticks_usec()-started)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	write_pose(digest,units)
	# Exercise teardown and re-entry after timing, including a near/far jump.
	for tick in 36:
		field.camera.global_position = Vector3(0.,3.,0.) if tick%12 < 6 else Vector3(130.,20.,-100.)
		for i in 12:
			var u := units[i]
			u.presentation.player.active = (tick+i)%7!=0
			u.kit.posture = (tick/12)%3
			u.presentation.advance(Vector3.FORWARD*1.7,DT)
		write_pose(digest,units.slice(0,12))
	var signature := digest.finish().hex_encode()
	active.sort()
	hidden.sort()
	print("Operator presentation CPU proof actors=",units.size()," ticks=",TICKS," active_batch_p50_us=",active[ROUNDS/2],
		" inactive_batch_p50_us=",hidden[ROUNDS/2]," state=",signature," active_samples=",active," inactive_samples=",hidden)
	units.clear()
	field.free()
	await process_frame
	quit()

func write_pose(digest: HashingContext, units: Array) -> void:
	for u in units:
		var v = u.presentation
		var m = v.motion
		var bones: Array[Transform3D] = []
		for bone in m.rig.get_bone_count():
			bones.append(m.rig.get_bone_global_pose(bone))
		digest.update(var_to_bytes([v.player.current_animation,v.player.current_animation_position,
			v.transform,u.position,u.move_goal,m.feet.samples,m.feet.influence,m.gait_state.tier,
			v.pose_clock.visible_last,v.pose_clock.reentry,m.close_arm!=null,m.weapon.layers,
			m.weapon.transform,m.port.transform,bones]))