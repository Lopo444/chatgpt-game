extends SceneTree

const FX = preload("res://src/tactical/field_effects.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var effects := FX.new()
	root.add_child(effects)
	var enabled := FX.SOFT_FLAG in OS.get_cmdline_user_args()
	effects.emit_piece(effects.plume,Vector3(0,0,-4),Color.WHITE,1.,Vector3.ZERO,1.,false,true)
	var first: MeshInstance3D = effects.live[0].node
	var original_mask := effects.soft_puff if enabled else effects.puff
	var checks := [first.material_override.albedo_texture==original_mask]
	camera.position = Vector3(0,0,90)
	checks.append(first.material_override.albedo_texture==original_mask)
	effects.emit_piece(effects.plume,Vector3(0,0,-4),Color.WHITE,1.,Vector3.ZERO,1.,false,true)
	checks.append(effects.live[1].node.material_override.albedo_texture==effects.puff)
	effects.recycle(0)
	camera.position = Vector3.ZERO
	effects.emit_piece(effects.plume,Vector3(0,0,-4),Color.WHITE,1.,Vector3.ZERO,1.)
	checks.append(effects.live[1].node==first and first.material_override.albedo_texture==effects.puff)
	for i in 144:
		effects.dust(Vector3(0,0,-2))
	checks.append(effects.live.size()+effects.pool.size()<=FX.LIMIT)
	effects.advance(5.)
	checks.append(effects.live.is_empty() and effects.pool.size()<=FX.LIMIT)
	var failures := checks.count(false)
	print("Layered field smoke flag=",enabled," reusable_checks=",checks.size()," failures=",failures)
	if failures:
		printerr(checks)
	effects.free()
	camera.free()
	quit(int(failures>0))
