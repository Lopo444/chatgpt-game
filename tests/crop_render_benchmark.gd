extends SceneTree
const Crops := preload("res://src/tactical/generation/crop_fields.gd")
var sample_label := ""
var count_bad := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-label="):
			sample_label = arg.get_slice("=",1)
	root.size = Vector2i(1920,1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "local"
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.hud.hide()
	var cover = field.battlefield_generator.ground_cover
	for crop in 3:
		var p := find_plot(cover,crop)
		if not p.is_finite():
			push_error("Missing test plot for %d" % crop)
			count_bad += 1
			continue
		var across: Vector2 = cover.palette.rows
		var spacing: float = Crops.ROW_SPACING[crop]
		p += across*(spacing*.5-fposmod(p.dot(across),spacing))
		pose(field,p,1.67)
		for i in 8:
			await process_frame
		await timing(field,cover,crop,p,false)
		await timing(field,cover,crop,p,true)
	field.free()
	for frame in 3:
		await process_frame
	quit(int(count_bad != 0))

func pose(field, at: Vector2, height: float) -> void:
	var eye := Vector3(at.x,0.,at.y)
	eye.y = field.terrain_services.surface_height(eye)+height
	field.camera.global_position = eye
	field.camera.look_at(eye+Vector3(.28,-.20,-1.))

func find_plot(cover,crop: int) -> Vector2:
	var best := Vector2.INF
	var score := INF
	for x in range(-465,466,5):
		for z in range(-465,466,5):
			var p := Vector2(x,z)
			var corners := [p,p+Vector2(0,-6),p+Vector2(-4,-5),p+Vector2(4,-5)]
			if not corners.all(func(at): return Crops.crop_at(cover.district.sample(Vector3(at.x,0.,at.y)).a)==crop and cover.free_ground(at,.7)):
				continue
			var d := p.distance_squared_to(Vector2(6,15))
			if d<score:
				score = d
				best = p
	return best

func count_geometry(cover) -> int:
	var tris := 0
	for tile in cover.grid.values():
		for batch in tile.get_children():
			var mesh: Mesh = batch.multimesh.mesh
			if cover.crop_meshes.has(mesh) or batch.has_meta("crop_kind"):
				for surface in mesh.get_surface_count():
					var arrays := mesh.surface_get_arrays(surface)
					var indices: Variant = arrays[Mesh.ARRAY_INDEX]
					var vertices: Variant = arrays[Mesh.ARRAY_VERTEX]
					tris += int(float(indices.size() if indices and not indices.is_empty() else vertices.size())/3.)*batch.multimesh.instance_count
	return tris

func timing(field,cover,crop: int,p: Vector2,walk: bool) -> void:
	var times := PackedFloat64Array()
	var tris := []
	await RenderingServer.frame_post_draw
	var previous := Time.get_ticks_usec()
	for i in 185:
		if walk:
			var step := float(i%92)*.38
			if i>=92:
				step = (91-float(i%92))*.38
			pose(field,p+Vector2(step,-step*.25),1.67)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i>=25:
			times.append((now-previous)/1000.)
		if i%30==0:
			tris.append(count_geometry(cover))
		previous = now
	times.sort()
	tris.sort()
	var name: String = ["wheat","corn","sunflower"][crop]
	print("%s %s %s median=%.2f p95=%.2f max=%.2f active_triangles=%d" % [sample_label,name,"walk" if walk else "still",times[80],times[151],times[-1],tris[floori(tris.size()*.5)]])
	if not walk and not sample_label.is_empty():
		check_screenshot(name)

func check_screenshot(name: String) -> void:
	var path := "user://crop_%s_%s.png" % [sample_label,name]
	if root.get_texture().get_image().save_png(path)!=OK:
		count_bad += 1
		push_error("Could not save "+path)
