extends SceneTree
## Live sector scale probe. Does not open or write any campaign save.
const Infantry := {"kind":"infantry","item":"rifle_squad","amount":4}
const Vehicle := {"kind":"vehicle","item":"main_battle_tank","amount":1}
var field
var count := 150
var failed := false
var sample_seconds := 3
var render_probe := false
var actor_probe := false
var no_close_cover := false
var headless_cpu_probe := false
var cpu_steps := 60
var route_slicing_probe := false
var probe_seed := 442217

func _initialize() -> void:
	run.call_deferred()

func require(ok: bool, message: String) -> bool:
	if not ok:
		printerr(message)
		failed = true
	return ok

func key(code: Key, pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	return event

func run() -> void:
	var graphics := DisplayServer.get_name() != "headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--units="):
			count = int(arg.get_slice("=",1))
		elif arg.begins_with("--seconds="):
			sample_seconds = clampi(int(arg.get_slice("=",1)),3,30)
		elif arg == "--render-probe":
			render_probe = true
		elif arg == "--actor-probe":
			actor_probe = true
		elif arg == "--route-slicing-probe":
			route_slicing_probe = true
		elif arg.begins_with("--cpu-seed="):
			probe_seed = clampi(int(arg.get_slice("=",1)),1,2147483647)
		elif arg.begins_with("--cpu-steps="):
			cpu_steps = clampi(int(arg.get_slice("=",1)),60,300)
		elif arg == "--headless-cpu-probe":
			headless_cpu_probe = true
			actor_probe = true
		elif arg == "--no-close-cover":
			no_close_cover = true
	if not require(count in [72,150,300],"Use --units=72, 150 or 300"):
		quit(1)
		return
	if headless_cpu_probe and graphics:
		printerr("--headless-cpu-probe requires --headless.")
		quit(2)
		return
	if graphics:
		root.borderless = true
		root.size = Vector2i(1920,1080)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		if render_probe:
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var team := []
	for i in count/2:
		team.append((Vehicle if i<int(float(count)/12.) else Infantry).duplicate())
	field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "sector"
	if headless_cpu_probe:
		field.map_seed = probe_seed
	field.campaign = {"snapshot":{},"participants":["a","b"],"waves":{},
		"map_size":"sector","blue_count":team.size(),"counters":team+team.duplicate(true)}
	field.field_control = true
	field.profile = true
	root.add_child(field)
	field.set_physics_process(false)
	field.tactics.profile_route_slicing = route_slicing_probe and headless_cpu_probe
	field.set_local_presentation_active(true)
	# Match the baseline sector probe: atmospheric lighting stays, but the
	# local rain audio and splash layer do not vary the handoff sample.
	field.battlefield_generator.landscape.set_weather_active(false)
	if not require(field.units.size()==count,"Generated sector did not deploy the requested roster"):
		field.free()
		quit(1)
		return
	for actor in field.units:
		actor.profile = actor_probe
	var friends: Array = field.units.filter(func(u): return u.kind=="infantry" and u.team==0)
	var lead = friends[0]
	var group: Array = friends.slice(0,4)
	field.hud.select_group(group)
	field.camera_position = lead.position+Vector3(0,55,35)
	field.camera_pitch = -.98
	field._update_camera()
	field.direct.focused = true
	if graphics:
		root.warp_mouse(Vector2(960,540))
		for i in 24:
			await RenderingServer.frame_post_draw
		require(is_instance_valid(field.orders.staged_view) and not field.orders.staged_view.visible,
			"Opening first-person view is staged but hidden")
		require(root.get_texture().get_image().get_size()==Vector2i(1920,1080),"Measured viewport is not 1080p")
		field.set_physics_process(true)
		await sample("rts")
		await RenderingServer.frame_post_draw
	if graphics and no_close_cover:
		# Diagnostic only, identical simulation and graphics preset. No player setting is written.
		field.battlefield_generator.ground_cover.hide()
	var before: Transform3D = field.camera.global_transform
	var staged: Node3D = field.orders.staged_view
	var switch_start := Time.get_ticks_usec()
	field.orders.command(KEY_V)
	require(field.orders.actor==lead and field.orders.first_person,"V did not enter infantry first person")
	require(not field.paused and field.selected==[lead],"Handoff changed pause or did not select the actor")
	var switch_cpu := Time.get_ticks_usec()-switch_start
	if graphics:
		require(field.orders.view==staged and field.orders.staged_view==null,
			"Opening handoff uses the staged assembly once")
		await RenderingServer.frame_post_draw
		print("SWITCH units=%d direction=into_first_person command_ms=%.3f next_frame_ms=%.3f" % [count,switch_cpu*.001,(Time.get_ticks_usec()-switch_start)*.001])
	# Send player movement to the active input adapter; leave the roster live.
	var old_pos: Vector3 = lead.position
	require(field.direct.handle(key(KEY_W)),"Direct movement input was not captured; the rendered probe needs window focus")
	if graphics:
		await sample("first_person")
	else:
		var cpu_times := PackedFloat64Array()
		var route_steps := PackedFloat64Array()
		var other_steps := PackedFloat64Array()
		var peaks: Array[Dictionary] = []
		var cpu_breakdown := PackedInt64Array()
		var ticks_before := 0
		var steps_to_run := cpu_steps if headless_cpu_probe else 60
		var warmup := clampi(floori(float(steps_to_run)*.25),15,45)
		for i in steps_to_run:
			await physics_frame
			if headless_cpu_probe and i==warmup:
				cpu_breakdown = script_breakdown()
				ticks_before = field.field_step
			var sample_start := Time.get_ticks_usec() if headless_cpu_probe and i>=warmup else 0
			var route_before: int = field.tactics.navigation_us if sample_start>0 else 0
			var tactics_before: int = field.tactics.elapsed_us if sample_start>0 else 0
			var intel_before: int = field.intel.elapsed_us if sample_start>0 else 0
			var calls_before: int = field.tactics.decisions if sample_start>0 else 0
			field._step_field(1./60.)
			if sample_start>0:
				var elapsed := (Time.get_ticks_usec()-sample_start)*.001
				var route: float = (field.tactics.navigation_us-route_before)*.001
				cpu_times.append(elapsed)
				if route>0.:
					route_steps.append(elapsed)
				else:
					other_steps.append(elapsed)
				peaks.append({"step":field.field_step,"total":elapsed,"route":route,
					"calls":field.tactics.decisions-calls_before,"orders":(field.tactics.elapsed_us-tactics_before)*.001,
					"intel":(field.intel.elapsed_us-intel_before)*.001})
		if headless_cpu_probe:
			print_cpu_probe(cpu_times,cpu_breakdown,field.field_step-ticks_before,steps_to_run-warmup)
			print_cpu_phases(route_steps,other_steps,peaks)
			print("HEADLESS_ROUTE_QUEUE enabled=",route_slicing_probe," queued=",field.tactics.profile_queued,
				" completed=",field.tactics.profile_completed," dropped=",field.tactics.profile_discarded,
				" highwater=",field.tactics.profile_highwater," max_wait_ticks=",field.tactics.profile_longest_wait)
	field.direct.handle(key(KEY_W,false))
	require(lead.position.distance_to(old_pos)>.05,"Direct movement during a live sector did not advance the actor")
	if graphics:
		await RenderingServer.frame_post_draw
	switch_start = Time.get_ticks_usec()
	field.orders.command(KEY_V)
	require(field.orders.actor==null and not field.direct.captured,"V did not release direct control")
	require(field.selected==group and field.camera.global_transform.is_equal_approx(before),"Handoff did not restore group and camera")
	switch_cpu = Time.get_ticks_usec()-switch_start
	if graphics:
		await RenderingServer.frame_post_draw
		print("SWITCH units=%d direction=back_to_rts command_ms=%.3f next_frame_ms=%.3f" % [count,switch_cpu*.001,(Time.get_ticks_usec()-switch_start)*.001])
		await sample("rts_return")
		check_streaming()
	require(field.field_step>0,"No game simulation was measured")
	field.free()
	for i in 3:
		await process_frame
	print("Sector handoff %s: %d units" % ["failed" if failed else "passed",count])
	quit(int(failed))

func print_cpu_probe(samples: PackedFloat64Array, before: PackedInt64Array, steps: int, expected: int) -> void:
	if not require(steps==expected and samples.size()==expected,"Unexpected post-warmup simulation sample count"):
		return
	samples.sort()
	print("HEADLESS_SIM units=%d seed=%d view=first_person steps=%d median_ms=%.3f p95_ms=%.3f worst_ms=%.3f excludes=draw_gpu,draw_cpu,frame_wait" % [
		count,probe_seed,steps,percentile(samples,.50),percentile(samples,.95),samples[-1]])
	var after := script_breakdown()
	var stats := PackedStringArray()
	var names := ["tactics","routing","intel","scan","movement","collision","reservation","hud"]
	for i in names.size():
		stats.append("%s=%.3f" % [names[i],(after[i]-before[i])*.001/maxi(1,steps)])
	print("HEADLESS_PROFILES ms_per_simulation_step ", " ".join(stats))


func print_cpu_phases(route_steps: PackedFloat64Array, other_steps: PackedFloat64Array, peaks: Array[Dictionary]) -> void:
	for phase in [{"tag":"route_active","times":route_steps},{"tag":"route_idle","times":other_steps}]:
		var times: PackedFloat64Array = phase.times
		if not times.is_empty():
			times.sort()
			print("HEADLESS_PHASE %s n=%d median_ms=%.3f p95_ms=%.3f" % [
				phase.tag,times.size(),percentile(times,.50),percentile(times,.95)])
	peaks.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.total>b.total)
	for row in peaks.slice(0,5):
		print("HEADLESS_PEAK step=%d total_ms=%.3f route_ms=%.3f route_calls=%d orders_ms=%.3f intel_ms=%.3f" % [
			row.step,row.total,row.route,row.calls,row.orders,row.intel])


func sample(mode: String) -> void:
	for i in 40:
		await RenderingServer.frame_post_draw
	var times := PackedFloat64Array()
	var draw_cpu := PackedFloat64Array()
	var draw_gpu := PackedFloat64Array()
	var draws := PackedFloat64Array()
	var animation_before: int = field.animation_us
	var script_before := script_breakdown() if actor_probe else PackedInt64Array()
	var ticks_before: int = field.field_step
	var physics_before: int = field.tick_us
	var start := Time.get_ticks_usec()
	var last := start
	while last-start<sample_seconds*1000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-last)*.001)
		if render_probe:
			var rid := root.get_viewport_rid()
			draw_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
			draw_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		last = now
	times.sort()
	var steps: int = field.field_step-ticks_before
	require(steps>0,"No live physics steps in "+mode)
	print("LIVE units=%d view=%s frames=%d median_ms=%.3f p95_ms=%.3f p99_ms=%.3f worst_ms=%.3f physics_ms_per_step=%.3f ticks=%d" % [
		count,mode,times.size(),percentile(times,.50),percentile(times,.95),percentile(times,.99),
		times[-1],float(field.tick_us-physics_before)*.001/maxi(1,steps),steps])
	if render_probe and not draw_cpu.is_empty():
		draw_cpu.sort()
		draw_gpu.sort()
		draws.sort()
		print("PROFILE view=%s render_cpu_ms=%.3f render_gpu_ms=%.3f draw_calls=%.0f animation_ms_per_step=%.3f" % [mode,percentile(draw_cpu,.5),percentile(draw_gpu,.5),percentile(draws,.5),(field.animation_us-animation_before)*.001/maxi(1,steps)])

	if actor_probe:
		var script_after := script_breakdown()
		var stats := PackedStringArray()
		var names := ["tactics","routing","intel","scan","movement","collision","reservation","hud"]
		for i in names.size():
			stats.append("%s=%.3f" % [names[i],(script_after[i]-script_before[i])*.001/maxi(1,steps)])
		print("SCRIPT view=",mode," ms_per_step ", " ".join(stats))

func script_breakdown() -> PackedInt64Array:
	var sums := PackedInt64Array([field.tactics.elapsed_us,field.tactics.navigation_us,field.intel.elapsed_us,0,0,0,field.reservation_us,field.hud_us])
	for actor in field.units:
		sums[3] += actor.scans_us
		sums[4] += actor.movement_us
		sums[5] += actor.collision_us
	return sums

func percentile(samples: PackedFloat64Array, fraction: float) -> float:
	return samples[clampi(ceili(samples.size()*fraction)-1,0,samples.size()-1)]

func check_streaming() -> void:
	var cover = field.battlefield_generator.ground_cover
	var spot := Vector2(51.,-44.)
	var destination: Vector2i = cover.cell(spot)
	cover.advance_tiles(spot,.016)
	require(cover.grid.size()==1 and cover.grid.has(destination) and cover.pending_tiles.size()==8,
		"After a camera jump, build only the closest detail tile")
	for i in 8:
		cover.advance_tiles(spot,.016)
	require(cover.grid.size()==9 and cover.pending_tiles.is_empty(),"All nine detail tiles arrive")
	var tile: Node3D = cover.grid[destination]
	var geometry := []
	for batch in tile.get_children():
		if batch.multimesh.instance_count>0:
			geometry.append([batch.multimesh.instance_count,batch.multimesh.get_instance_transform(0)])
	cover.advance_tiles(spot+Vector2(120.,0.),.016)
	require(not tile.visible and not cover.grid.has(destination),"Abandon old tiles on a camera jump")
	cover.advance_tiles(spot,.016)
	var rebuilt: Node3D = cover.grid[destination]
	var again := []
	for batch in rebuilt.get_children():
		if batch.multimesh.instance_count>0:
			again.append([batch.multimesh.instance_count,batch.multimesh.get_instance_transform(0)])
	require(geometry==again,"Streaming camera jumps do not change seeded decoration")
