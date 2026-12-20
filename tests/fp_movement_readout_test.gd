extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const READOUT := preload("res://src/tactical/fp_movement_readout.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	if not condition:
		errors+=1
		printerr(description)

func run() -> void:
	var state := READOUT.new()
	check(state.sample(0,false,false,0.,.016)=="","Idle standing must be quiet")
	check(state.sample(2,false,false,0.,.016)=="Prone","Prone must have a readable cue")
	for i in 10:
		check(state.sample(0,false,true,0.,.016)=="","Startup must not be presented as blocked")
	for i in 18:
		state.sample(0,false,true,0.,.016)
	check(state.blocked,"Sustained command without motion must be reported")
	state.sample(0,false,true,.24,.016)
	check(state.blocked,"A single jittering sample must not clear blockage")
	for i in 9:
		state.sample(0,false,true,.24,.016)
	check(not state.blocked,"Actual motion clears blockage")
	state.sample(0,false,true,0.,.9)
	check(not state.blocked and state.slow_time==0.,"Frame hitch must reset rather than accumulate")

	var field=FIELD.instantiate()
	field.map_size="small"
	field.map_seed=81210
	field.strategic_region_metadata=""
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.paused=false
	var unit: TacticalUnit
	for candidate: TacticalUnit in field.units:
		if candidate.team==0 and candidate.kind=="infantry" and candidate.deployed() and candidate.shelter<0:
			unit=candidate
			break
	if not is_instance_valid(unit):
		printerr("FPS test could not find a friendly infantry unit")
		quit(2)
		return
	field.hud.select_all(unit)
	field.orders.toggle()
	var expected := READOUT.FLAG in OS.get_cmdline_user_args()
	var label = field.orders.movement_label
	check(is_instance_valid(label)==expected,"Only opt-in first-person handoff may allocate a label")
	if is_instance_valid(label):
		label.set_process(false)
		unit.set_posture(1)
		var view: Transform3D=field.camera.global_transform
		unit.move_goal=unit.position+Vector3.RIGHT*4.
		unit.velocity=Vector3.ZERO
		var goal:=unit.move_goal
		for i in 29:
			label._process(.016)
		check(label.visible and label.text=="Crouched  /  Movement blocked","Real handoff shows stance and sustained blocked command")
		check(field.camera.global_transform==view and unit.move_goal==goal,"Feedback must not write camera or movement")
		field.direct.focus(false)
		label._process(.016)
		check(not label.visible and not label.movement.blocked,"Focus loss hides and resets")
		field.direct.focus(true)
		unit.move_goal=unit.position+Vector3.RIGHT*4.
		label._process(.016)
		check(label.text=="Crouched" and not label.movement.blocked,"Focus recovery must not inherit a blocked interval")
		field.paused=true
		label._process(.016)
		check(not label.visible and label.movement.slow_time==0.,"Pause hides and resets")
		field.paused=false
	field.orders.leave()
	await process_frame
	check(not field.orders.actor and not is_instance_valid(label),"Returning to RTS disposes the FPS readout")
	field.free()
	await process_frame
	print("FPS locomotion readout opt-in=",expected," errors=",errors)
	quit(0 if errors==0 else 1)
