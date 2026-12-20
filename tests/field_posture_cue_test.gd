extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_seed=442217
	root.add_child(field)
	field.set_physics_process(false)
	field.set_process(false)
	await physics_frame
	var actor: TacticalUnit
	for unit: TacticalUnit in field.units:
		if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.kit.fire:
			actor=unit
			break
	if not actor:
		printerr("No detailed infantry controller in fixture")
		quit(1)
		return
	var expected := "--shared-pose-cues" in OS.get_cmdline_user_args()
	var director = field.posture_presentation
	var checks := [is_instance_valid(director)==expected]
	field.hud.select_all(actor)
	var original: int=actor.kit.posture
	field.orders.command(KEY_C)
	checks.append(actor.kit.posture==(original+1)%3)
	field.orders.command(KEY_V)
	checks.append(field.orders.actor==actor)
	field.paused=true
	field._step_field(.3)
	if expected:
		checks.append(director.emitted==0)
	field.paused=false
	for step in 9:
		await physics_frame
		field._step_field(1./60.)
	if expected:
		checks.append(director.emitted==1)
	field.orders.command(KEY_Z)
	field.orders.command(KEY_V)
	for step in 18:
		await physics_frame
		field._step_field(1./60.)
	if expected:
		checks.append(director.emitted==2)
	checks.append(field.orders.actor==null)
	var failures := checks.count(false)
	print("Shared posture cue field flag=",expected," checks=",checks.size()," failures=",failures)
	if failures:
		printerr(checks)
	field.free()
	quit(int(failures>0))
