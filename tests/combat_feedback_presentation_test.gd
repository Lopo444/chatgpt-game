extends SceneTree
## Normal Quick battle: existing health state and contact presentation, no new map.
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1

func run() -> void:
	root.size = Vector2i(1280,720)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "small"
	field.map_seed = 81214
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	await process_frame
	var first: TacticalUnit = field.units[0]
	var second: TacticalUnit = field.units[1]
	var hud = field.hud
	field.effects.set_blood(0,false)
	hud.select_all(first)
	hud.refresh(.11)
	await process_frame
	check(hud.unit_health.size.x >= 32. and hud.condition_label.size.x >= 91.,"HP and text fit the normal 720p inspector")
	var start := first.hp
	first.suppression = .82
	hud.refresh(.11)
	check(first.hp == start and hud.condition_label.text == "HIGH STRESS","Stress cannot display as HP loss")
	first.take_hit(13.,Vector3.ZERO,true,false)
	hud.refresh(.11)
	check(first.hp == start-13. and hud.condition_label.text == "−13 HP", "Real health loss remains visible with blood off")
	hud.update_selected_condition(first,hud.feedback_until+1)
	check(hud.condition_label.text=="HIGH STRESS","Loss receipt expires back to separate stress")
	hud.select_all(second)
	hud.refresh(.11)
	check(not hud.condition_label.text.begins_with("−"),"Switching the inspected unit does not leak damage state")
	var fx = field.effects
	var camera := root.get_camera_3d()
	var at := camera.global_position - camera.global_basis.z * 5.
	fx.bullet_hit(at,"wood",Vector3.FORWARD)
	check(fx.live.any(func(x): return x.node.mesh==fx.splinter),"Wood uses a distinct fragment shape")
	fx.bullet_hit(at,"soil",Vector3.UP)
	check(fx.live.any(func(x): return x.node.mesh==fx.plume and is_equal_approx(x.life,.64)),
		"Ground contact retains the broad diffuse dust profile")
	for i in 250:
		fx.bullet_hit(at,"metal",Vector3.FORWARD)
	check(fx.live.size()<=fx.SURFACE_LIMIT and fx.get_child_count()<=fx.LIMIT,"Contact storm stays within allocation limit")
	var keep := fx.live[0].node as MeshInstance3D
	fx.bullet_hit(at,"soil",Vector3.UP)
	check(fx.live[0].node==keep and keep.visible,"Saturation does not evict older shared effects")
	fx.advance(4.)
	check(fx.live.is_empty() and fx.pool.size()<=fx.SURFACE_LIMIT,"Effects expire to bounded reusable pool")
	print("Normal feedback: hits, stress, blood off, pooling; failures ",failures)
	field.free()
	quit(int(failures>0))
