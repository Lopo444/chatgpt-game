extends SceneTree
var label := ""
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ground-label="):
			label = arg.get_slice("=",1)
	root.size = Vector2i(1920,1080)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "small"
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.hud.hide()
	var g = field.battlefield_generator
	if g.ground_cover:
		g.ground_cover.hide()
		g.ground_cover.set_process(false)
	var tile := g.root.get_node("HeightfieldTerrain/TerrainVisual") as MeshInstance3D
	var material := tile.material_override as ShaderMaterial
	if label == "before":
		material.set_shader_parameter("near_surfaces",false)
	else:
		var bundled: bool = material.get_shader_parameter("near_surfaces")
		check(bundled,"The ground loads the bundled scans")
		for slot in ["farm_albedo","grass_albedo"]:
			var tex := material.get_shader_parameter(slot) as Texture2D
			check(tex != null and tex.get_width() == 2048,"High-resolution "+slot+" is present")
		for slot in ["farm_normal","grass_normal"]:
			var tex := material.get_shader_parameter(slot) as Texture2D
			if "--quality=performance" in OS.get_cmdline_user_args():
				check(tex==null,"Performance skips normal maps")
			else:
				check(tex != null and tex.get_width() == 1024,"Detail normal "+slot+" is present")
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var anchor := Vector3(11,0,27)
		var eye: Vector3 = anchor+Vector3.UP*(field.terrain_services.surface_height(anchor)+1.63)
		field.camera.global_position = eye
		field.camera.look_at(eye+Vector3(-.16,-.43,-1.))
		await capture("field_edge")
		var point := Vector3(32.,0.,43.)
		var close: Vector3 = point+Vector3.UP*(field.terrain_services.surface_height(point)+1.43)
		field.camera.global_position = close
		field.camera.look_at(close+Vector3(.19,-.51,-1.))
		await capture("close_soil")
		field.camera_position = Vector3(5,86,float(field.battlefield_half)+13.)
		field.camera_pitch = -.97
		field.camera_yaw = .12
		field._update_camera()
		await capture("overhead")
	field.free()
	for i in 3:
		await process_frame
	quit(int(failed))

func capture(view: String) -> void:
	var times := PackedFloat64Array()
	for i in 20:
		await RenderingServer.frame_post_draw
	var previous := Time.get_ticks_usec()
	for i in 125:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-previous)/1000.)
		previous = now
	times.sort()
	print("%s %s frame ms median %.2f p95 %.2f" % [label,view,times[62],times[118]])
	if not label.is_empty():
		var path := "user://ground_%s_%s.png" % [label,view]
		check(root.get_texture().get_image().save_png(path)==OK,"Saved terrain comparison")
