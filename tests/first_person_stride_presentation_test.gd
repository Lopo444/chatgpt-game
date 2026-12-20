extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ARM := preload("res://src/tactical/arm_view.gd")
const STRIDE := preload("res://src/tactical/first_person_stride_presentation.gd")
var error_count := 0

func _initialize() -> void:
	run.call_deferred()

func check(good: bool, message: String) -> void:
	if not good:
		error_count+=1
		printerr(message)

func run() -> void:
	var sample := STRIDE.new()
	for i in 90:
		sample.tick(Vector2(5.,-3.),1./60.)
	check(sample.offset(0.).x<-.005 and sample.cant(0.).length()<.085,
		"Strafe visual response must be readable and bounded.")
	check(sample.offset(1.)==Vector3.ZERO and sample.cant(1.)==Vector3.ZERO,
		"Visual offset must vanish when the view is settled.")
	var still := sample.offset(.25)
	sample.tick(Vector2(-40.,40.),0.)
	check(still==sample.offset(.25),"A paused pose must not advance.")
	for i in 100:
		sample.tick(Vector2.ZERO,1./60.)
	check(sample.offset(0.).length()<.0001,"Stopping should settle rather than retain a visual offset.")
	sample.tick(Vector2(INF,1.),1./60.)
	check(sample.offset(0.)==Vector3.ZERO,"Invalid movement must not poison presentation.")
	var field = FIELD.instantiate()
	field.map_size="small"
	field.map_seed=81210
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	var unit: TacticalUnit
	for actor: TacticalUnit in field.units:
		if actor.kind=="infantry" and actor.team==0 and actor.deployed():
			unit=actor
			break
	if not unit or not ARM.available():
		check(false,"The detailed local first-person model must bind for the integration test.")
		field.free()
		quit(1)
		return
	field.hud.select_all(unit)
	field.orders.toggle()
	var view = field.orders.view
	check(view is ARM and view.assembly!=null,"Uses the actual detailed model, not the fallback.")
	if not view is ARM:
		field.free()
		quit(1)
		return
	var expected := STRIDE.FLAG in OS.get_cmdline_user_args()
	check(is_instance_valid(view.stride)==expected,"Feature must be opt-in on the detailed local view.")
	var camera: Transform3D = field.camera.global_transform
	var state: Dictionary = unit.kit.snapshot()
	var goal := unit.move_goal
	unit.velocity=field.camera.global_basis.x*4.8
	for i in 65:
		view.update_pose(unit,1./60.)
	check(camera.is_equal_approx(field.camera.global_transform) and unit.kit.snapshot()==state and unit.move_goal==goal,
		"Pose change touched camera, locomotion, or infantry state.")
	if expected:
		check(view.stride.offset(0.).x<-.004,"Actual detailed hands used the stride response.")
		var offset: Vector3 = view.stride.offset(0.)
		unit.velocity=Vector3.ZERO
		view.update_pose(unit,0.)
		check(view.stride.offset(0.)==offset,"Freezing the detailed view freezes its response.")
	field.orders.leave()
	await process_frame
	check(not field.orders.actor and not is_instance_valid(view),"Returning to RTS discards local pose state.")
	field.free()
	await process_frame
	print("First-person stride detail check: opt_in=",expected," failures=",error_count)
	quit(0 if error_count==0 else 1)