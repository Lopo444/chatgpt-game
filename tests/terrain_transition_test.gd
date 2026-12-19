extends SceneTree
## Fixed seed and cameras for before/after terrain checks.
var failed := false
var capture_label := ""
var size_key := "small"

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-label="):
			capture_label = arg.get_slice("=",1)
		if arg == "--local-map":
			size_key = "local"
	root.size = Vector2i(1280,720)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = size_key
	root.add_child(field)
	field.set_physics_process(false)
	field.set_process(false)
	field.hud.hide()
	field.camera_position = Vector3(5,86,float(field.battlefield_half)+13.)
	field.camera_pitch = -.97
	field.camera_yaw = .12
	field._update_camera()
	if capture_label != "before":
		verify_seam(field)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		await view("overhead")
		var extent: float = field.battlefield_half
		var eye := Vector3(10.,0.,extent-11.)
		eye.y = field.terrain_services.surface_height(eye)+1.7
		field.camera.global_position = eye
		field.camera.look_at(eye+Vector3(.23,-.09,1.))
		await view("eye_level")
	field.free()
	if not failed:
		print("Terrain continuity checks passed.")
	quit(int(failed))

func verify_seam(field) -> void:
	var generated: Node3D = field.battlefield_generator.root
	var inside := generated.get_node("HeightfieldTerrain/TerrainVisual") as MeshInstance3D
	var outside := generated.get_node("OuterHills") as MeshInstance3D
	var interior: Array = field.terrain_services.relief.original
	var backdrop := outside.mesh.surface_get_arrays(0)
	var resolution: int = field.terrain_services.surface_resolution
	var stride := resolution+1
	check(outside.material_override == inside.material_override,"Paint fades across a shared field material")
	check(outside.get_child_count() == 0,"Backdrop has no collision nodes")
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		var tiles := generated.get_node("HeightfieldTerrain").find_children("*","MeshInstance3D",false,false)
		check(tiles.any(func(tile): return tile.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),"Flat tiles don't cast banded self-shadows")
	check(backdrop[Mesh.ARRAY_VERTEX].size() == resolution*4*13,"Backdrop vertex budget is unchanged")
	var matching := {}
	var extent: float = field.battlefield_half
	for i in backdrop[Mesh.ARRAY_VERTEX].size():
		var position: Vector3 = backdrop[Mesh.ARRAY_VERTEX][i]
		if absf(maxf(absf(position.x),absf(position.z))-extent)>.002:
			continue
		var cell := Vector2i(((Vector2(position.x,position.z)/extent+Vector2.ONE)*(.5*resolution)).round())
		var sample := cell.y*stride+cell.x
		var original: Vector3 = interior[Mesh.ARRAY_VERTEX][sample]
		var normal: Vector3 = interior[Mesh.ARRAY_NORMAL][sample]
		check(original.distance_to(position)<.002,"Shared edge position %s" % cell)
		check(normal.distance_to(backdrop[Mesh.ARRAY_NORMAL][i])<.001,"Shared edge normal %s" % cell)
		matching[cell] = true
	check(matching.size() == resolution*4,"All four backdrop borders align")

func view(mode: String) -> void:
	var times := PackedFloat64Array()
	await RenderingServer.frame_post_draw
	var last := Time.get_ticks_usec()
	for i in 110:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 24:
			times.append((now-last)/1000.)
		last = now
	times.sort()
	print("%s %s %s frame ms median %.2f p95 %.2f" % [size_key,capture_label,mode,times[floori(times.size()*.5)],times[ceili(times.size()*.95)-1]])
	if not capture_label.is_empty():
		var path := "user://terrain_%s_%s_%s.png" % [size_key,capture_label,mode]
		check(root.get_texture().get_image().save_png(path) == OK,"Saved comparison screenshot")
