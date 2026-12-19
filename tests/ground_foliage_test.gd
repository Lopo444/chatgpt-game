extends SceneTree
## Fixed eye-level roadside comparison using the actual tactical scene.
var failed := false
var label := ""
var performance := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-label="):
			label = arg.get_slice("=",1)
		if arg == "--quality=performance":
			performance = true
	root.size = Vector2i(1280,720)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "small"
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.hud.hide()
	if label == "before" and is_instance_valid(field.battlefield_generator.ground_cover):
		field.battlefield_generator.ground_cover.hide()
		field.battlefield_generator.ground_cover.set_process(false)
	var start := Vector3(11,0,27)
	var eye: Vector3 = start + Vector3.UP*(field.terrain_services.surface_height(start)+1.65)
	field.camera.global_position = eye
	field.camera.look_at(eye+Vector3(-.35,-.15,-1.))
	for i in 8:
		await process_frame
	var cover = field.battlefield_generator.ground_cover
	if label != "before" and DisplayServer.get_name() != "headless":
		check(cover != null and cover.plants.size() == 4,"Ground cover exists without private art")
		if cover:
			check(not cover.grid.is_empty() and cover.grid.size() <= 9,"Bounded camera-local foliage window")
			var count := inspect_cover(cover,field)
			check(count > 0,"Visible field has grass instances")
			if cover.native_foliage:
				check(count <= (1100 if performance else 2520),"Native foliage stays within its instance budget")
			print("Active foliage instances ",count)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		await capture("roadside")
		var meadow := Vector3(24.,0.,48.)
		meadow.y = field.terrain_services.surface_height(meadow)+1.65
		field.camera.global_position = meadow
		field.camera.look_at(meadow+Vector3(.9,-.22,-.46))
		for i in 5:
			await process_frame
		await capture("meadow")
		if label != "before" and cover:
			check(cover.grid.size() <= 9,"Camera panning reuses the bounded foliage window")
	field.free()
	if not failed:
		print("Ground foliage checks passed.")
	quit(int(failed))

func inspect_cover(cover, field) -> int:
	var count := 0
	for tile in cover.grid.values():
		for batch in tile.get_children():
			check(batch is MultiMeshInstance3D and batch.get_child_count() == 0,"Foliage only creates visual batches")
			for i in batch.multimesh.instance_count:
				var at: Vector3 = batch.multimesh.get_instance_transform(i).origin
				var mark: Color = cover.district.sample(at)
				check(mark.r <= .11 and mark.a <= .96,"No foliage on roads or water")
				check(absf(at.y-field.terrain_services.surface_height(at)) < .03,"Ground cover follows actual terrain")
				if cover.native_foliage and batch.multimesh.mesh == cover.plants[3]:
					check(mark.a > .27 and mark.a < .45,"Cut stubble stays in harvested fields")
				if not cover.crop_meshes.has(batch.multimesh.mesh):
					count += 1
	return count

func capture(view: String) -> void:
	var times := PackedFloat64Array()
	await RenderingServer.frame_post_draw
	var previous := Time.get_ticks_usec()
	for i in 110:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 24:
			times.append((now-previous)/1000.)
		previous = now
	times.sort()
	print("%s %s frame ms median %.2f p95 %.2f" % [label,view,times[floori(times.size()*.5)],times[ceili(times.size()*.95)-1]])
	if not label.is_empty():
		check(root.get_texture().get_image().save_png("user://foliage_%s_%s.png" % [label,view]) == OK,"Saved foliage comparison")
