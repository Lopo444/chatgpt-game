extends SceneTree
const Crops := preload("res://src/tactical/generation/crop_fields.gd")
const LABELS := ["wheat","corn","sunflower"]
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func run() -> void:
	check(Crops.crop_at(.30)==0 and Crops.crop_at(.35)==1 and Crops.crop_at(.41)==2 and Crops.crop_at(.55)==-1,"Field colors identify crop varieties without changing the terrain plan")
	for crop in 3:
		check(Crops.stage(crop,1)==Crops.Stage.DORMANT,"Winter has no standing crop")
		check(Crops.stage(crop,5)==Crops.Stage.YOUNG,"Spring is young")
		check(Crops.stage(crop,8)==Crops.Stage.MATURE,"Summer is mature")
		check(Crops.stage(crop,11)==Crops.Stage.CUT,"Autumn is harvested")
	if not Array(OS.get_cmdline_user_args()).any(func(arg): return arg.begins_with("--crop-month=")):
		var date := Time.get_unix_time_from_datetime_string("2025-08-12T12:00:00")
		check(Crops.season_month(date,42.)==8 and Crops.season_month(date,-31.)==2,"The battle date respects opposite hemispheres")
	if DisplayServer.get_name()=="headless":
		quit(int(failed))
		return
	root.size = Vector2i(1280,720)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "local"
	# Exercise the three legacy crop families in one fixture. The cohesive
	# district test varies the seed to exercise all three on fresh battles.
	field.campaign = {"snapshot":{},"terrain_changes":{"version":2,"map_size":"local","seed":field.map_seed,
		"impacts":[],"holes":[],"walls":[],"removed":[],"district_version":4,"profile":"mixed",
		"legacy_layout":false,"clear_routes":true},"counters":[],"blue_count":0}
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.hud.hide()
	var cover = field.battlefield_generator.ground_cover
	check(cover != null,"Ground foliage is available")
	var month: int = field.battlefield_generator.crop_month
	for crop in 3:
		var phase := Crops.stage(crop,month)
		var standing := phase in [Crops.Stage.YOUNG,Crops.Stage.MATURE]
		var mesh: Mesh = cover.crop_meshes[crop]
		var far: Mesh = cover.crop_far_meshes[crop]
		check((mesh != null) == standing and (far != null) == standing,"Only growing crops produce standing meshes")
		if standing:
			var close_paint := mesh.surface_get_material(0) as ShaderMaterial
			var far_paint := far.surface_get_material(0) as ShaderMaterial
			check(close_paint.shader.resource_path.ends_with("crop_photo.gdshader"),"The close crop uses photo shading")
			var photo := close_paint.get_shader_parameter("photo") as Texture2D
			check(photo != null and photo.get_width()<=1024 and photo.get_height()<=1024,"Crop photo uses a bounded runtime texture")
			check(not far_paint.shader.resource_path.ends_with("crop_photo.gdshader"),"Distant crops skip photo shading")
		if not standing and (crop!=0 or not cover.native_foliage):
			continue
		var point := find_plot(cover,crop)
		check(point.is_finite(),"A plot exists for "+LABELS[crop])
		if not point.is_finite():
			continue
		var across: Vector2 = cover.palette.rows
		var spacing: float = Crops.ROW_SPACING[crop]
		point += across*(spacing*.5-fposmod(point.dot(across),spacing))
		var eye := Vector3(point.x,0.,point.y)
		eye.y = field.terrain_services.surface_height(eye)+1.68
		field.camera.global_position = eye
		field.camera.look_at(eye+Vector3(.28,-.16,-1.))
		for i in 8:
			await process_frame
		if not standing:
			var stubble := cover.plants[3] as Mesh
			var found := false
			for tile in cover.grid.values():
				for batch in tile.get_children():
					found = found or batch.multimesh.mesh==stubble
			check(found == (phase==Crops.Stage.CUT),"Harvest leaves stubble; dormant fields have no standing plants")
			continue
		var count := 0
		for tile in cover.grid.values():
			for batch in tile.get_children():
				if int(batch.get_meta("crop_kind",-1)) != crop:
					continue
				count += batch.multimesh.instance_count
				for j in batch.multimesh.instance_count:
					var at: Vector3 = batch.multimesh.get_instance_transform(j).origin
					var mark: Color = cover.district.sample(at)
					check(Crops.crop_at(mark.a)==crop and mark.r<=.11 and cover.free_ground(Vector2(at.x,at.z),.27),"Plants stay in their own field and off objects")
		check(count>0 and cover.grid.size()<=9 and cover.crop_row_cache.size()<=24,LABELS[crop]+" renders in bounded visible tiles")
		print("month ",month," ",LABELS[crop]," height ",mesh.get_aabb().size.y," instances ",count)
		if "--capture-crops" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png("user://crop_%s_%02d.png" % [LABELS[crop],month])==OK,"Saved crop screenshot")
	if month==8:
		var camera: Vector3 = field.camera.global_position
		var point := Vector2(camera.x,camera.z)
		var key: Vector2i = cover.cell(point)
		check(cover.crop_row_cache.has(key),"Crops cache the camera tile")
		cover.disturb(point,1.2)
		check(not cover.crop_row_cache.has(key),"Ground changes invalidate cached crop positions")
		for i in 4:
			await process_frame
		check(cover.crop_row_cache.has(key),"Crop position cache is rebuilt on return")
	field.free()
	for i in 3:
		await process_frame
	if not failed:
		print("Crop field tests passed.")
	quit(int(failed))

func find_plot(cover,crop: int) -> Vector2:
	var best := Vector2.INF
	var score := INF
	for x in range(-465,466,5):
		for z in range(-465,466,5):
			var p := Vector2(x,z)
			var check_points := [p,p+Vector2(0,-6),p+Vector2(-4,-5),p+Vector2(4,-5)]
			if not check_points.all(func(at): return Crops.crop_at(cover.district.sample(Vector3(at.x,0.,at.y)).a)==crop and cover.free_ground(at,.7)):
				continue
			var d := p.distance_squared_to(Vector2(6,15))
			if d<score:
				score = d
				best = p
	return best
