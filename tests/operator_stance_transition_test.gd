extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const DT := 1./60.
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		errors+=1
		printerr(why)

func pose(visual, ticks: int) -> void:
	for i in ticks:
		visual.advance(Vector3.ZERO,DT)

func y_at(visual) -> float:
	return visual.motion.rig.get_bone_global_pose(visual.motion.feet.hips).origin.y

func run() -> void:
	var field = FIELD.instantiate()
	field.map_seed=81210
	field.map_size="small"
	field.strategic_region_metadata=""
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.paused=false
	var unit: TacticalUnit
	for member: TacticalUnit in field.units:
		if member.team==0 and member.kind=="infantry" and member.deployed():
			unit=member
			break
	check(is_instance_valid(unit),"Native stance witness requires actual infantry.")
	if not unit:
		field.free()
		quit(2)
		return
	var visual=unit.presentation
	var expect_detailed:=OS.get_environment("FIELD_PORTABLE")!="1"
	check(is_instance_valid(visual.motion)==expect_detailed,"Detailed stance tests must not substitute portable meshes.")
	if not visual.motion:
		unit.set_posture(1)
		check(is_equal_approx(visual.scale.y,.72),"Portable fallback crouch remains immediate.")
		unit.set_posture(2)
		check(is_equal_approx(visual.scale.y,.38),"Portable fallback prone remains immediate.")
	else:
		visual.player.active=true
		field.camera.global_position=unit.position+Vector3(0.,8.,-27.)
		field.camera.make_current()
		unit.set_posture(0)
		pose(visual,90)
		var standing:=y_at(visual)
		unit.set_posture(1)
		pose(visual,90)
		var crouched:=y_at(visual)
		if "--stance-trace" in OS.get_cmdline_user_args():
			for key in ["ops/ready","ops/low","ops/up","ops/down"]:
				var clip: Animation=visual.player.get_animation(key)
				for i in clip.get_track_count():
					if clip.track_get_type(i)==Animation.TYPE_POSITION_3D and str(clip.track_get_path(i)).contains("Hips"):
						var stamps: Array[float]=[]
						for j in 9:
							stamps.append(clip.position_track_interpolate(i,clip.length*float(j)/8.).y)
						print("clip=",key," span=",clip.length," hip track=",clip.track_get_path(i)," y samples=",stamps)
		unit.set_posture(2)
		pose(visual,100)
		var prone:=y_at(visual)
		var peak:=prone
		var jump:=0.
		var previous:=prone
		var frames:=0
		unit.set_posture(1)
		for i in 65:
			pose(visual,1)
			var y:=y_at(visual)
			peak=maxf(peak,y)
			jump=maxf(jump,absf(y-previous))
			previous=y
			if visual.player.current_animation=="ops/up":
				frames+=1
			if "--stance-trace" in OS.get_cmdline_user_args() and i%5==0:
				print("frame=",i," pose=",visual.player.current_animation," time=",visual.player.current_animation_position," hips=",y)
		print("Core stance hips standing=",standing," crouched=",crouched," prone=",prone,
			" rise_peak=",peak," biggest_step=",jump," rise_frames=",frames)
		check(peak-crouched<.045 and frames<25 and jump<.11,
			"Prone-to-crouch must land near authored crouch without the secondary rise.")
		check(absf(y_at(visual)-crouched)<.025 and visual.player.current_animation=="ops/low","Authored crouch settles normally.")
		field.hud.select_all(unit)
		field.orders.toggle()
		check(field.orders.actor==unit and field.orders.first_person,"Use actual direct-control handoff.")
		field.orders.command(KEY_Z)
		check(unit.kit.posture==2,"Use the real first-person prone input.")
		pose(visual,70)
		field.orders.command(KEY_CTRL)
		check(unit.kit.posture==1,"Use the real first-person crouch input.")
		pose(visual,6)
		var prior_clip: StringName=visual.player.current_animation
		var prior_playhead: float=visual.player.current_animation_position
		field.orders.leave()
		pose(visual,2)
		check(not field.orders.actor and unit.kit.posture==1 and prior_clip==&"ops/up"
			and visual.player.current_animation==prior_clip and visual.player.current_animation_position>prior_playhead,
			"Returning to RTS must continue the same existing rise clip and actor.")
		field.hud.select_all(unit)
		field.orders.command(KEY_C)
		check(unit.kit.posture==2,"Use the normal RTS posture order to reverse mid-rise.")
		pose(visual,1)
		check(visual.player.current_animation=="ops/down" and visual.player.current_animation_position>.1,
			"An early reversal must enter down near the current hip rather than at frame zero.")
		pose(visual,70)
		check(absf(y_at(visual)-prone)<.05 and visual.player.current_animation=="ops/flat","Interrupted animation settles to prone.")
		field.camera.global_position=unit.position+Vector3(0.,3.,-5.)
		unit.set_posture(0)
		pose(visual,105)
		check(visual.motion.feet.samples>0 and visual.motion.feet.influence>.5,"Nearby detailed pose reacquires actual ground correction.")
		unit.set_posture(2)
		pose(visual,3)
		check(not visual.motion.feet.locks[0].is_finite() and not visual.motion.feet.locks[1].is_finite(),"Former foot anchors cannot survive the prone transition.")
		for i in visual.motion.rig.get_bone_count():
			check(visual.motion.rig.get_bone_global_pose(i).is_finite(),"A stance blend produced a non-finite bone.")
	field.free()
	await process_frame
	print("Core stance animation failures=",errors)
	quit(0 if errors==0 else 1)
