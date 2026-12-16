extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.borderless = true
	root.size = Vector2i(2560,1440) if "large" in OS.get_cmdline_user_args() else Vector2i(1920,1080)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	root.add_child(field)
	field.paused = true
	field.camera_position = Vector3(0,94,134)
	field._update_camera()
	field.set_process(false)
	field.hud.select_all()
	field.hud.refresh(1.0)
	var timings := []
	for i in 65:
		var start := Time.get_ticks_usec()
		field.hud.refresh(0.016)
		await RenderingServer.frame_post_draw
		if i>=5:
			timings.append(Time.get_ticks_usec()-start)
	timings.sort()
	print("Field paused median us ",timings[29]," p95 ",timings[56]," static ",OS.get_static_memory_usage())
	for mode in ["normal","unshadowed","unlit"]:
		if mode=="unshadowed":
			for light in field.find_children("*","DirectionalLight3D",true,false):
				light.shadow_enabled = false
		if mode=="unlit":
			root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path: String = "res://tools/reports/"+"field"+mode+str(img.get_width())
		img.save_png(path+".png")
		img.resize(720,405,Image.INTERPOLATE_LANCZOS)
		img.save_png(path+"-small.png")
		print(path)
		if not "diagnose" in OS.get_cmdline_user_args():
			break
	field.free()
	quit()
