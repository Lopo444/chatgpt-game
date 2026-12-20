extends "res://tools/terrain_landform_render_review.gd"
## Separate native review: toggles geometry, not the ground shader.
const FORM := preload("res://src/tactical/generation/experimental_relief_formations.gd")
const SUITE := [[81214,"local","temperate"],[81213,"huge","forest"]]

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var dry := "--relief-render-dry-run" in args
	if FORM.FLAG not in args or dry!=(DisplayServer.get_name()=="headless") or "--terrain-landform-finish" in args:
		printerr("Use the isolated relief review launcher; headless is planning only.")
		quit(2)
		return
	output="user://terrain_relief_comparison"
	if not dry:
		DirAccess.make_dir_recursive_absolute(output)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var pairs: Array = []
	for row in SUITE:
		var stock = world(row,false)
		var compare = world(row,true)
		var baseline: TacticalTerrainServices = stock.terrain_services
		var candidate: TacticalTerrainServices = compare.terrain_services
		var base = stock.battlefield_generator
		var changed = compare.battlefield_generator
		if not candidate.region.formations or baseline.region.formations or base.district.raster.get_data()!=changed.district.raster.get_data():
			printerr("Relief comparison could not pair the same generated land use.")
			quit(2)
			return
		var view := match_view(stock,compare)
		if view.is_empty():
			printerr("No shared eye-level camera with a visible relief difference at ",row[0])
			quit(2)
			return
		var eye: Vector3 = view.eye
		var target: Vector3 = view.target
		pairs.append({"seed":row[0],"eye":[eye.x,eye.y,eye.z],"target":[target.x,target.y,target.z],
			"stock_eye_height":view.stock_eye_height,"relief_eye_height":view.relief_eye_height,
			"visible_sample_delta_m":view.delta})
		stock.free()
		compare.free()
		await process_frame
		print("Matched relief camera seed=",row[0]," eye=",eye," target=",target," relief probe shift=",view.delta)
		if dry:
			continue
		for trial in 4:
			var variant := trial in [1,2]
			var label := "relief" if variant else "stock"
			var field = world(row,variant)
			field.camera.global_position=eye
			field.camera.look_at(target)
			field.camera.make_current()
			for frame in 35:
				await RenderingServer.frame_post_draw
			var durations: Array[float] = []
			var then := Time.get_ticks_usec()
			for frame in 100:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				durations.append(float(now-then)/1000.)
				then=now
			durations.sort()
			results.append({"seed":row[0],"variant":label,"trial":trial+1,
				"median_frame_ms":durations[50],"p95_frame_ms":durations[95]})
			var screenshot := root.get_texture().get_image()
			if not screenshot or screenshot.is_empty() or screenshot.save_png("%s/%s-%s-run%s.png" % [output,row[0],label,trial+1])!=OK:
				printerr("Could not save a real rendered capture.")
				quit(2)
				return
			field.free()
			await process_frame
	if dry:
		print("Terrain relief dry review verified: ",pairs.size()," matched camera pairs; no rendering measured.")
		quit(0)
		return
	var destination := FileAccess.open(output+"/results.json",FileAccess.WRITE)
	if not destination:
		quit(2)
		return
	destination.store_string(JSON.stringify({"cameras":pairs,"samples":results}, "  "))
	destination.close()
	print("Rendered matched terrain review saved: ",ProjectSettings.globalize_path(output))
	quit(0)

func world(row: Array, use_relief: bool):
	var field = FIELD.instantiate()
	field.map_seed=row[0]
	field.map_size=row[1]
	field.map_biome=row[2]
	field.strategic_region_metadata=""
	if use_relief:
		Engine.set_meta(FORM.REVIEW_META,true)
	root.add_child(field)
	if use_relief:
		Engine.remove_meta(FORM.REVIEW_META)
	field.set_physics_process(false)
	field.set_process(false)
	field.hud.hide()
	return field

func match_view(stock, candidate) -> Dictionary:
	var a: TacticalTerrainServices = stock.terrain_services
	var b: TacticalTerrainServices = candidate.terrain_services
	var base = stock.battlefield_generator
	var extent := minf(base.half_extent*.54,218.)
	var best := {}
	var score := 0.09
	for j in range(-8,9):
		for i in range(-8,9):
			var point := Vector3(i*extent/8.,0.,j*extent/8.)
			var z: Color = base.district.sample(point)
			if z.a<.51 or z.a>.93 or z.r>.10 or z.b>.08:
				continue
			var comfort := absf(a.surface_height(point)-b.surface_height(point))
			if comfort>.20:
				continue
			var blocked := false
			for lot in base.obstacles:
				var pos: Vector3 = lot.position
				if Vector2(pos.x-point.x,pos.z-point.z).length_squared()<100.:
					blocked=true
					break
			if blocked:
				continue
			for direction: Vector3 in [Vector3.FORWARD,Vector3.LEFT,Vector3.BACK,Vector3.RIGHT]:
				var test_point := point+direction*37.
				var diff := absf(a.surface_height(test_point)-b.surface_height(test_point))
				if diff<=score:
					continue
				score=diff
				var eye := Vector3(point.x,maxf(a.surface_height(point),b.surface_height(point))+1.67,point.z)
				best={"eye":eye,"target":eye+direction*11.+Vector3.DOWN*1.2,
					"stock_eye_height":eye.y-a.surface_height(point),
					"relief_eye_height":eye.y-b.surface_height(point),"delta":diff}
	return best