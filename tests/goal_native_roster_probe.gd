extends SceneTree
## User-started 1080p Quick Battle probe. The dry run checks the workload only.

const SIZE := Vector2i(1920,1080)
const SECOND := 1000000
const MIN_FPS := 30

class ProbeField extends "res://src/tactical/rts_demo.gd":
	var churn := false
	var replacements := 0
	var held_ticks := 0
	var sample_start := -1
	var queued_size := 0
	var target: TacticalUnit
	var lead: TacticalUnit
	var workload_failed := false

	func _spawn_armies() -> void:
		var supply := wave_members(unit_limit/2-unit_limit/12,unit_limit/12)
		var friendly := Entry.positions(self,supply,0,0,true)
		var opposing := Entry.positions(self,supply,0,1,true)
		if friendly.size()!=supply.size() or opposing.size()!=supply.size():
			return
		for i in supply.size():
			_spawn_unit(0,supply[i].kind,friendly[i])
			_spawn_unit(1,supply[i].kind,opposing[i])

	func _physics_process(dt: float) -> void:
		var age := field_step-sample_start
		if sample_start>=0 and not ended and not paused:
			if age%45==0:
				var anchor := lead.position+Vector3.FORWARD*12.
				for i in 12:
					var point := anchor+Vector3(float(i%4-2)*1.1,0.,float(i/4)*1.7)
					point.y = terrain_height_at(point)+.8
					effects.dust(point)
			if churn:
				if not target and age==30:
					if active_roster_size()!=unit_limit or not purchase("Infantry","Soldier"):
						workload_failed = true
					else:
						queued_size = units.size()
						for candidate: TacticalUnit in units:
							if candidate!=lead and candidate.team==0 and candidate.kind=="infantry" and candidate.deployed() and not selected.has(candidate):
								target = candidate
								break
				if target and target.alive and eta<=1. and feedback=="Entry blocked / waiting for room":
					held_ticks += 1
					target.take_hit(target.hp,Vector3.ZERO,false,false)
		super._physics_process(dt)
		if target and not target.alive and dispatch.is_empty():
			if units.size()!=queued_size+1 or units.back().tactical_id!=queued_size+1:
				workload_failed = true
			else:
				replacements += 1
			target = null

var field: ProbeField
var count := 72
var seed_value := 442217
var seconds := 12
var churn := false
var dry := false
var failed := false
var result := {}

func _initialize() -> void:
	run.call_deferred()

func require(ok: bool, message: String) -> bool:
	if not ok:
		printerr(message)
		failed = true
	return ok

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--units="):
			count = int(arg.get_slice("=",1))
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=",1))
		elif arg.begins_with("--seconds="):
			seconds = int(arg.get_slice("=",1))
		elif arg=="--churn":
			churn = true
		elif arg=="--dry-workload":
			dry = true
	var profile := OS.get_environment("MERIDIAN_GOAL_PROFILE").replace("\\","/").trim_suffix("/")
	var user_dir := OS.get_user_data_dir().replace("\\","/")
	var reports := ProjectSettings.globalize_path("res://tools/reports/").replace("\\","/")
	var args := OS.get_cmdline_user_args()
	if not require(profile.begins_with(reports) and user_dir.begins_with(profile+"/"),
			"Start this probe with the Windows runner so userdata stays in the isolated report directory.") \
			or not require(dry==(DisplayServer.get_name()=="headless"),"Native and dry modes must use their matching display driver.") \
			or not require(count in range(24,321,2) and seconds in range(8,61),"Use 24–320 even actors and 8–60 seconds.") \
			or not require("--quick-active-admission" in args and "--layered-field-smoke" in args and "--shared-pose-cues" in args,
				"Use the same three milestone opt-ins in every case."):
		quit(1)
		return

	field = ProbeField.new()
	field.name = "RTSDemo"
	field.unit_limit = count
	field.map_size = "sector"
	field.map_seed = seed_value
	field.churn = churn
	field.profile = true
	root.add_child(field)
	if not require(field.units.size()==count,"Could not deploy the requested opening roster."):
		quit(1)
		return
	field.effects.random.seed = seed_value
	var terrain = field.battlefield_generator.landscape
	result = {"seed":seed_value,"target_roster":count,"churn":churn,"headless":dry,
		"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"quality":terrain.preset,
		"terrain_material":terrain.terrain_material_source,"road_material":terrain.road_material_source,
		"sky":terrain.sky_state,"weather_layer":terrain.pilot_enabled,"tick_hz":Engine.physics_ticks_per_second,
		"views":{}}
	var infantry := 0
	var detailed := 0
	for unit: TacticalUnit in field.units:
		if unit.kind=="infantry":
			infantry += 1
			if is_instance_valid(unit.presentation) and is_instance_valid(unit.presentation.motion):
				detailed += 1
	var fp_art := preload("res://src/tactical/arm_view.gd").available()
	result["soldier_art"] = {"infantry":infantry,"detailed":detailed,"first_person_arms":fp_art}
	if not dry and not require(infantry>0 and infantry==detailed and fp_art,
			"Native capacity results require detailed infantry and first-person arm assets."):
		field.queue_free()
		field=null
		for i in 4:
			await process_frame
		quit(1)
		return
	var group: Array = field.units.filter(func(u): return u.team==0 and u.kind=="infantry").slice(0,4)
	field.lead = group[0]
	field.hud.select_group(group)
	field.camera_position = field.lead.position+Vector3(0,24,21)
	field.camera_pitch = -.78
	field._update_camera()
	if not dry:
		root.borderless = true
		root.size = SIZE
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		root.warp_mouse(Vector2(960,540))
		for i in 45:
			await RenderingServer.frame_post_draw
		require(root.get_texture().get_image().get_size()==SIZE,"Viewport did not render at 1920×1080.")
		result["resolution"] = [root.size.x,root.size.y]
		result["vsync"] = DisplayServer.window_get_vsync_mode()
		field.direct.focused = root.has_focus()
	else:
		field.direct.focused = true
	field.paused = false
	await sample("rts")
	var previous_camera: Transform3D = field.camera.global_transform
	field.orders.toggle()
	if require(field.orders.actor==field.lead and field.orders.first_person and field.direct.captured,
			"Could not enter first person with the selected actor."):
		var from: Vector3 = field.lead.position
		var forward := InputEventKey.new()
		forward.keycode = KEY_W
		forward.pressed = true
		require(field.direct.handle(forward),"Could not start the first-person movement sample.")
		await sample("first_person")
		forward.pressed = false
		field.direct.handle(forward)
		require(field.lead.position.distance_to(from)>.05,"First-person movement never advanced.")
		field.orders.toggle()
		var expected_group := group.filter(func(unit): return is_instance_valid(unit) and unit.deployed())
		require(not field.orders.actor and field.selected==expected_group,"Surviving RTS selection did not survive the handoff.")
		require(field.camera.global_transform.is_equal_approx(previous_camera),"RTS camera did not survive the handoff.")
	result["valid"] = not failed
	result["meets_30_fps"] = not dry and not failed and result.views.rts.meets_30 and result.views.first_person.meets_30
	var report := FileAccess.open("user://roster_probe.json",FileAccess.WRITE)
	if require(report!=null,"Could not write the isolated report."):
		report.store_string(JSON.stringify(result,"\t")+"\n")
		report.close()
	print("Roster probe ", "workload" if dry else "native", ": ", JSON.stringify(result))
	field.queue_free()
	field=null
	for i in 4:
		await process_frame
	quit(int(failed))

func sample(mode: String) -> void:
	var before := field.field_step
	var prior_replacements := field.replacements
	var prior_holds := field.held_ticks
	var before_roster := field.active_roster_size()
	field.sample_start = before
	var windows := PackedInt32Array()
	windows.resize(seconds)
	var intervals := PackedFloat64Array()
	var focused := true
	var slow_usec := 0
	var longest_slow := 0
	var start := Time.get_ticks_usec()
	var previous := start
	if dry:
		while field.field_step-before<seconds*Engine.physics_ticks_per_second and not field.ended:
			await physics_frame
	else:
		while previous-start<seconds*SECOND and not field.ended:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			focused = focused and root.has_focus()
			var elapsed := now-start
			var interval := now-previous
			slow_usec = slow_usec+interval if interval*MIN_FPS>SECOND else 0
			if slow_usec>0:
				longest_slow = maxi(longest_slow,mini(now,start+seconds*SECOND)-(now-slow_usec))
			if elapsed<seconds*SECOND:
				windows[elapsed/SECOND] += 1
				intervals.append(interval*.001)
			previous = now
	field.sample_start = -1
	var ticks := field.field_step-before
	var replacements := field.replacements-prior_replacements
	var holds := field.held_ticks-prior_holds
	var comparable := absi(ticks-seconds*Engine.physics_ticks_per_second)<=seconds*3+2
	var view := {"ticks":ticks,"ticks_comparable":comparable,"active_start":before_roster,
		"active_end":field.active_roster_size(),"history_end":field.units.size(),
		"placements_held":holds,"replacements":replacements}
	require(focused and not field.workload_failed and not field.ended and before_roster==count and view.active_end==count
		and (not churn or (holds>=1 and replacements>=1)),"Incomplete or interrupted workload in "+mode)
	if not dry:
		intervals.sort()
		var consecutive := 0
		var worst_windows := 0
		for frames: int in windows:
			consecutive = consecutive+1 if frames<MIN_FPS else 0
			worst_windows = maxi(worst_windows,consecutive)
		view.merge({"windows_fps":Array(windows),"longest_slow_windows":worst_windows,
			"longest_slow_frames_ms":longest_slow*.001,"p50_ms":percentile(intervals,.5),
			"p95_ms":percentile(intervals,.95),"p99_ms":percentile(intervals,.99),
			"meets_30":worst_windows==0 and comparable})
		var image := root.get_texture().get_image()
		require(image.get_size()==SIZE and image.save_png("user://"+mode+".png")==OK,"Could not capture 1080p quality in "+mode)
	result.views[mode] = view

func percentile(intervals: PackedFloat64Array, fraction: float) -> float:
	return -1. if intervals.is_empty() else intervals[ceili(intervals.size()*fraction)-1]
