extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.get_node("GameManager").start_new_game("usa")
	await process_frame
	await process_frame
	var view: StrategicMapView = main.get_node("MainUI").map_view
	var atlas = view.atlas
	check(view.visible and view.map_mode == StrategicMapView.MapMode.GLOBAL, "Earth not active")
	check(view.size.x <= view.zoom*360.0 + 0.01, "repeated world")
	check(view.global_position.x+view.size.x <= main.get_node("MainUI").size.x+1, "clipped map")
	print("Earth size ", view.size, " pos ",view.global_position)
	for sample in [[-81.7,41.45,"usa"], [2.35,48.85,"fra"],[-0.12,51.5,"gbr"],[139.7,35.68,"jpn"],[151.2,-33.87,"aus"],[12.4534,41.9033,"vat"],[-30,0,""],[-87,44,""],[0,-88,"ata"]]:
		var code: int = atlas.code_at(sample[0],sample[1])
		check(atlas.countries[code].id == sample[2], "Unexpected pick " + str(sample))
		var point := Vector2(sample[0], sample[1])
		check(view._screen_to_map(view._map_to_screen(point)).distance_to(point)<0.00005, "projection")
	check(atlas.code_at(-180,0)==atlas.code_at(180,0), "seam")
	check(absf(GeographicProjection.distance_km(Vector2(179,0), Vector2(-179,0))-222.39)<0.1, "dateline distance")
	view._select_region(view._map_to_screen(Vector2(-121.49,38.58)))
	check(view.location.get("territory_id") == "region_usa_california", "California")
	var battle = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	check(not battle.set_campaign_location({"region_id":"x","longitude":200,"latitude":0}), "invalid coordinate")
	check(battle.set_campaign_location(view.location), "campaign location")
	root.add_child(battle)
	var metadata = battle.battlefield_generator.metadata
	check(metadata.region_id == "region_usa_california" and absf(metadata.longitude+121.49)<0.0001, "battle location")
	battle.free()
	view._select_region(view._map_to_screen(Vector2(2.35,48.85)))
	check(view.game_state.selected_country_id == "fra", "France selection")
	view._select_region(view._map_to_screen(Vector2(139.7,35.68)))
	check(view.game_state.selected_country_id == "fra", "inspection changed country")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tools/reports/earth.png")
		var timings := []
		for i in 100:
			var frame := Time.get_ticks_usec()
			view.zoom = view.zoom_min * pow(2.0, i / 20.0)
			view.camera_offset = Vector2(wrapf(i * 1.3,-180,180),35)
			view.queue_redraw()
			await RenderingServer.frame_post_draw
			timings.append(Time.get_ticks_usec()-frame)
		timings.sort()
		print("Pan/zoom median_us ",timings[49]," p95_us ",timings[94]," VRAM ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	var start := Time.get_ticks_usec()
	var fresh = preload("res://src/world/earth_atlas.gd").new()
	print("Index us ",Time.get_ticks_usec()-start)
	start = Time.get_ticks_usec()
	for key in fresh.tiles.keys().slice(0,128):
		var parts = key.split("/")
		check(not fresh.tile(int(parts[0]),int(parts[1]),int(parts[2])).is_empty(), "tile decode")
	print("128 tiles us ",Time.get_ticks_usec()-start," cache ",fresh.cache.size())
	check(fresh.cache.size()==64,"cache limit")
	main.free()
	if failures==0:
		print("Earth tests passed.")
	quit(1 if failures else 0)
