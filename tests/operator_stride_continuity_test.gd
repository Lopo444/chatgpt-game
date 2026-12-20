extends SceneTree
const BASE := preload("res://scenes/tactical/rts_demo.tscn")
const CLOCK := preload("res://src/tactical/operator_stride_continuity.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors+=1
		printerr(message)

func run() -> void:
	var state:=CLOCK.new()
	check(state.gait(.19,false)=="","A near-idle unit must not keep switching to a moving loop.")
	check(state.gait(.30,false)=="march" and state.gait(.16,false)=="march","A real start must survive near-stop jitter.")
	check(state.gait(.08,false)=="","A real stop must return to standing.")
	check(state.gait(3.2,false)=="run" and state.gait(2.97,false)=="run","Run band must survive threshold jitter.")
	check(state.gait(2.7,false)=="march","Movement loop slows when speed falls below the exit threshold.")
	check(CLOCK.transfer_phase(&"ops/march",&"ops/run",.3,1.2)==.25,"Standing gait retains normalized phase.")
	check(CLOCK.transfer_phase(&"ops/run",&"ops/crawl",.3,1.2)<0.,"Prone movement cannot inherit the standing gait phase.")
	var reentered := state.budget(20000.,.9,true)
	check(state.reentry and reentered<=CLOCK.ENTRY_SAMPLE,"First visible frame must not catch up a hitch.")
	var count:=0
	for i in 60:
		if state.budget(20000.,1./60.,true)>0.:
			count+=1
	check(count>=6 and count<=10,"Far LOD must use fewer samples than near.")
	check(state.budget(0.,.8,false)==0. and state.pending==0.,"An inactive pose clock must discard elapsed time.")
	check(state.budget(0.,.35,true)<=CLOCK.ENTRY_SAMPLE and state.reentry,"Return to view must not repay hidden accumulated time.")

	var field=BASE.instantiate()
	field.map_size="small"
	field.map_seed=81210
	field.strategic_region_metadata=""
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	var unit: TacticalUnit
	for candidate: TacticalUnit in field.units:
		if candidate.team==0 and candidate.kind=="infantry" and candidate.deployed():
			unit=candidate
			break
	if not is_instance_valid(unit):
		check(false,"Native operator witness missing.")
	else:
		var visual = unit.presentation
		var detailed := OS.get_environment("FIELD_PORTABLE")!="1"
		check((visual.motion!=null)==detailed,"Detailed and portable paths must remain independent.")
		var actual_position := unit.global_position
		var actual_goal := unit.move_goal
		if detailed and visual.motion:
			field.camera.global_position=unit.global_position+Vector3(0.,3.,5.)
			field.camera.make_current()
			var motion = visual.motion
			var player: AnimationPlayer = visual.player
			check(player.callback_mode_process==AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL,"Detailed mixer must have one sample writer.")
			player.active=true
			visual.advance(Vector3.FORWARD*1.8,1./60.)
			check(player.current_animation=="ops/march","Native detailed model enters its actual marching animation.")
			player.seek(player.current_animation_length*.44,false)
			var march_phase:=player.current_animation_position/player.current_animation_length
			visual.advance(Vector3.FORWARD*4.1,1./60.)
			var run_phase:=player.current_animation_position/player.current_animation_length
			print("Stride transition ",march_phase," to ",run_phase," clip=",player.current_animation," run loop=",player.get_animation("ops/run").loop_mode," march loop=",player.get_animation("ops/march").loop_mode)
			check(player.current_animation=="ops/run" and absf(run_phase-march_phase)<.08 and run_phase>.32,"Native run crossfade retained the standing stride phase.")
			player.active=false
			visual.advance(Vector3.ZERO,.75)
			player.active=true
			visual.advance(Vector3.FORWARD*1.75,.75)
			check(visual.pose_clock.reentry and player.current_animation=="ops/march","Native visual sampler resumes using current movement after inactivity.")
			for i in motion.rig.get_bone_count():
				check(motion.rig.get_bone_global_pose(i).is_finite(),"A native operator bone became non-finite.")
		else:
			visual.advance(Vector3.FORWARD*2.2,1./60.)
			check(visual.pose_clock==null,"Portable fallback must not allocate its own detailed pose clock.")
		check(unit.global_position==actual_position and unit.move_goal==actual_goal,"Core pose changes must not mutate actor translation or orders.")
	field.free()
	await process_frame
	print("Core operator animation portable=",OS.get_environment("FIELD_PORTABLE")," failures=",errors)
	quit(0 if errors==0 else 1)
