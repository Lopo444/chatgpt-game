extends SceneTree

const Binding = preload("res://src/tactical/generation/structure_capsule_binding.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var body := StaticBody3D.new()
	var a := CharacterBody3D.new()
	var b := CharacterBody3D.new()
	root.add_child(body)
	root.add_child(a)
	root.add_child(b)
	a.collision_mask = 7
	a.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	a.floor_snap_length = .23
	a.floor_constant_speed = false
	b.collision_mask = 3
	var binding := Binding.new()
	await process_frame
	var checks := [not Engine.is_in_physics_frame() and not binding.attach(a,body,16)]
	await physics_frame
	checks.append(not binding.attach(a,body,3))
	checks.append(binding.attach(a,body,16))
	checks.append(binding.owns(a) and not binding.owns(b))
	checks.append(a.collision_mask==23 and a.motion_mode==CharacterBody3D.MOTION_MODE_GROUNDED and
		is_equal_approx(a.floor_snap_length,.16) and a.floor_constant_speed and b.collision_mask==3)
	checks.append(a.get_collision_exceptions().has(body))
	checks.append(not binding.release(b,true) and not binding.release(a,false))
	checks.append(binding.release(a,true))
	checks.append(a.collision_mask==7 and a.motion_mode==CharacterBody3D.MOTION_MODE_FLOATING and
		is_equal_approx(a.floor_snap_length,.23) and not a.floor_constant_speed and not a.get_collision_exceptions().has(body))
	a.add_collision_exception_with(body)
	checks.append(binding.attach(a,body,16) and binding.release(a,true) and a.get_collision_exceptions().has(body))
	checks.append(binding.attach(b,body,16) and not binding.discard_missing())
	b.free()
	checks.append(binding.discard_missing())
	a.free()
	body.free()
	var failures := checks.count(false)
	print("Structure capsule binding checks=",checks.size()," failures=",failures)
	if failures:
		printerr(checks)
	quit(int(failures>0))
