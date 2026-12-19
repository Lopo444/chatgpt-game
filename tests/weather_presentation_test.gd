extends SceneTree
## Rendered check. Run with --weather=rain, --weather=clear, or --weather-pilot-off.
var failed := false
var capture := AudioEffectCapture.new()
var cue_capture := AudioEffectCapture.new()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Weather pilot check requires the rendered audio and graphics path.")
		quit(1)
		return
	root.size = Vector2i(1280,720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	capture.buffer_length = .2
	AudioServer.add_bus_effect(0,capture)
	AudioServer.add_bus()
	var cue_bus := AudioServer.bus_count-1
	AudioServer.set_bus_name(cue_bus,"TestControlCue")
	cue_capture.buffer_length = 1.
	AudioServer.add_bus_effect(cue_bus,cue_capture)
	var args := OS.get_cmdline_user_args()
	var baseline := "--weather-pilot-off" in args
	var rainy := "--weather=rain" in args
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "small"
	root.add_child(field)
	field.set_physics_process(false)
	field.set_process(false)
	var sky = field.battlefield_generator.landscape
	var splashes = sky.rain_splashes
	var splash_enabled := rainy and not baseline and not "--rain-splashes-off" in args and not "--quality=performance" in args
	check((splashes != null) == splash_enabled,"Splash effect follows weather and graphics settings")
	var rain: AudioStreamPlayer = sky.rain_ambience
	check((rain != null) == (rainy and not baseline),"One ambience layer only for enabled rain")
	if rainy:
		var paint: StandardMaterial3D = sky.precipitation.draw_pass_1.material
		check((paint.albedo_texture != null) == not baseline,"Rain uses staged mask only when enabled")
		check(sky.precipitation.amount == 1450,"Rain particle budget unchanged")
		if rain:
			check(rain.playing and rain.stream.loop,"Rain starts and is set to loop")
			check(rain.stream.get_length() >= 17.9,"Outdoor wash uses the longer loop")
	verify_surface_classification()
	measure_setup(field)
	await sample("rts")
	check(not splashes or visible_splashes(splashes) == 0,"No ground splashes at overhead height")
	var rain_level := await sample_mix(capture)
	check((rain_level > .0001) == (rain != null),"Rain reaches the master mix only when enabled")
	var cue: AudioStreamPlayer = field.control_cue
	check((cue != null) == not baseline,"Mode cue follows baseline switch")
	if cue:
		check(cue.bus == &"Master","The control cue shares the game's master volume")
		cue.bus = &"TestControlCue"
	field.selected.clear()
	field.orders.command(KEY_V)
	check(not field.orders.actor and (not cue or not cue.playing),"Invalid possession stays silent")
	field.hud.select_all(field.units[0])
	cue_capture.clear_buffer()
	field.orders.command(KEY_V)
	check(field.orders.actor != null and field.orders.first_person,"Entered first person")
	check(not cue or cue.playing,"Entry cue plays")
	field.hud.refresh(1.0)
	if cue:
		check(await sample_mix(cue_capture) > .0001,"Entry cue reaches the audio mix")
	if rain:
		check(rain.playing and sky.rain_ambience == rain,"First person keeps the same rain player")
	await sample("first_person")
	if splashes:
		await verify_splashes(splashes)
	if rain:
		await verify_rain_cover(field,sky,rain,splashes)
	if rain:
		Engine.max_fps = 60
		rain.seek(rain.stream.get_length() - .25)
		await create_timer(.65).timeout
		check(rain.playing and rain.get_playback_position() < 1.0,"Rain wraps without stopping")
	if cue:
		cue.stop()
	field.direct.focused = true
	var back := InputEventKey.new()
	back.keycode = KEY_V
	back.pressed = true
	check(field.direct.handle(back) and not field.orders.actor,"V returned through the direct input path")
	check(not cue or cue.playing,"Return cue plays")
	field.set_local_presentation_active(false)
	check(not splashes or (not splashes.is_physics_processing() and visible_splashes(splashes) == 0),"Inactive view clears and suspends splashes")
	check((not rain or not rain.playing) and (not cue or not cue.playing),"Leaving tactical view stops both sounds")
	field.set_local_presentation_active(true)
	check(not rain or rain.playing,"Returning to tactical view restarts the rain")
	check(not splashes or splashes.is_physics_processing(),"Returning to the active battle restarts splash updates")
	field.free()
	check(not is_instance_valid(rain) and not is_instance_valid(cue),"Battlefield owns both players")
	AudioServer.remove_bus(cue_bus)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	quit(int(failed))

func visible_splashes(splashes) -> int:
	var count := 0
	for sprite in splashes.sprites:
		if sprite.visible:
			count += 1
	return count

func verify_surface_classification() -> void:
	var ground := TacticalTerrainServices.new()
	var field := Vector3.ZERO
	var road := Vector3(10,0,0)
	var water := Vector3(-10,0,0)
	ground.register_road(road,Vector2(4,4),0.)
	ground.register_water(water,Vector2(4,4),0.)
	check(ground.rain_surface(field) == TacticalTerrainServices.RainSurface.SOFT,"Open ground is soft")
	check(ground.rain_surface(road) == TacticalTerrainServices.RainSurface.HARD,"Pavement is hard")
	check(ground.rain_surface(water) == TacticalTerrainServices.RainSurface.WATER,"Open water is excluded")
	ground.register_bridge(water,Vector2(4,4),0.)
	check(ground.rain_surface(water) == TacticalTerrainServices.RainSurface.HARD,"Deck takes precedence over water")
	var district = preload("res://src/tactical/generation/district.gd").new()
	district.extent = 2.
	district.scale = 1.
	district.raster = Image.create(4,4,false,Image.FORMAT_RGBA8)
	district.raster.set_pixel(2,2,Color(.7,.26,0,.55))
	district.raster.set_pixel(3,2,Color(.7,.9,0,.55))
	ground.plan = district
	check(ground.rain_surface(field) == TacticalTerrainServices.RainSurface.SOFT,"Unpaved regional tracks stay soft")
	check(ground.rain_surface(Vector3.RIGHT) == TacticalTerrainServices.RainSurface.HARD,"Paved regional roads keep larger splashes")
	ground.free()

func verify_splashes(splashes) -> void:
	Engine.max_fps = 60
	await create_timer(.55).timeout
	check(splashes.sprites.size() == 16 and visible_splashes(splashes) > 0,"Ground contacts animate within a fixed pool")
	var soft_count := 0
	for sprite in splashes.sprites:
		if sprite.visible and sprite.mesh == splashes.soft_mesh:
			soft_count += 1
			check(sprite.material_override.albedo_color.a < .2,"Soft ground splashes use low opacity")
	check(soft_count > 0 and splashes.soft_mesh.size.y < splashes.hard_mesh.size.y * .5,"Grass splashes render smaller than paved ones")

func verify_rain_cover(field, sky, rain: AudioStreamPlayer, splashes) -> void:
	Engine.max_fps = 60
	check(rain.bus == &"Field Rain" and sky.rain_filter != null,"Rain has a dedicated filter bus")
	check(not sky.rain_covered and rain.volume_db == -16.,"Open sky uses unattenuated rain")
	capture.clear_buffer()
	var exposed := await sample_mix(capture)
	var start := rain.get_playback_position()
	var eye: Vector3 = field.camera.global_position
	var roof := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(22.,.25,22.)
	collider.shape = slab
	roof.add_child(collider)
	field.add_child(roof)
	roof.global_position = eye+Vector3.UP*3.
	await create_timer(.60).timeout
	check(not splashes or visible_splashes(splashes) == 0,"Solid roof prevents covered ground contacts")
	check(sky.rain_covered and rain.volume_db <= -26. and sky.rain_filter and sky.rain_filter.cutoff_hz < 700.,"Covered rain fades and loses its high frequencies")
	check(rain.playing and rain.get_playback_position() > start,"Entering cover keeps the same playback")
	capture.clear_buffer()
	var sheltered := await sample_mix(capture)
	check(sheltered > .0001 and sheltered < exposed*.55,"The game mix retains quieter audible rain under cover")
	field.camera.global_position = eye+Vector3.RIGHT*14.
	await create_timer(.55).timeout
	check(not sky.rain_covered and is_equal_approx(rain.volume_db,-16.),"Walking clear of the roof restores outdoor rain")
	roof.queue_free()
	field.camera.global_position = eye
	await create_timer(.35).timeout
	check(not splashes or visible_splashes(splashes) > 0,"Uncovered ground resumes splashes")

func sample_mix(effect: AudioEffectCapture) -> float:
	var peak := 0.
	for i in 8:
		await create_timer(.075).timeout
		peak = maxf(peak,mixed_peak(effect))
	return peak

func mixed_peak(effect: AudioEffectCapture) -> float:
	var peak := 0.
	for frame in effect.get_buffer(effect.get_frames_available()):
		peak = maxf(peak, maxf(absf(frame.x),absf(frame.y)))
	return peak

func measure_setup(field) -> void:
	field.camera_position = field.blue_spawn + Vector3(0,72,42)
	field._update_camera()
	field.hud.refresh(1.0)

func sample(mode: String) -> void:
	var prefix := "baseline" if "--weather-pilot-off" in OS.get_cmdline_user_args() else ("rain" if "--weather=rain" in OS.get_cmdline_user_args() else "clear")
	if "--rain-splashes-off" in OS.get_cmdline_user_args():
		prefix = "no_splashes"
	var times := PackedFloat64Array()
	await RenderingServer.frame_post_draw
	var prev := Time.get_ticks_usec()
	for i in 96:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i >= 24:
			times.append((now-prev)/1000.0)
		prev = now
	times.sort()
	print("%s %s frame ms median %.2f p95 %.2f" % [prefix,mode,times[floori(times.size()*.5)],times[ceili(.95*times.size())-1]])
	if "--weather-pilot-capture" in OS.get_cmdline_user_args():
		var screenshot := root.get_texture().get_image()
		var path := "user://%s_%s.png" % [prefix,mode]
		check(screenshot.save_png(path) == OK,"Saved comparison frame")
