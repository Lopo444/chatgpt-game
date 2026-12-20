extends Node3D
## Canonical single-scene RTS operations demo.
const CONTROL_CUE := preload("res://assets/audio/sfx/sfx_control_switch_v01.wav")
const Carriers = preload("res://src/tactical/carriers.gd")
const UnitScript = preload("res://src/tactical/tactical_unit.gd")
const NavigationScript = preload("res://src/tactical/tactical_navigation.gd")
const BattlefieldGeneratorScript = preload("res://src/tactical/generation/procedural_battlefield.gd")
const FirstBattle = preload("res://src/tactical/first_battle.gd")
const ObjectiveScript = preload("res://src/tactical/systems/objective_manager.gd")
const StatisticsScript = preload("res://src/tactical/systems/battle_statistics.gd")
var clarity_marker: TacticalOrderMarker
const GroupNavigation := preload("res://src/tactical/group_navigation.gd")
const OrderMarkerScript = preload("res://src/tactical/systems/order_marker.gd")
# PROCEDURAL_BATTLEFIELD_FLAGSHIP_V1
static var requested_sector := ""
@export_enum("small", "medium", "large", "huge","local","sector","region","theater","bavaria","ukraine") var map_size: String = "medium"
@export_enum("temperate", "forest", "desert", "snow", "coastal", "urban") var map_biome: String = "temperate"
@export var map_seed: int = 442217
@export_file("*.json") var strategic_region_metadata: String = "res://data/tactical/strategic_region.json" # BATTLEFIELD_SYSTEMS_V2
var campaign := {}
const LiveCottage := preload("res://src/tactical/generation/cottage_live_profile.gd")
const EstateEntry := preload("res://src/tactical/generation/estate_live_entry.gd")
var live_cottage: RefCounted
var boarding := false
var feedback := ""
var building_feedback_serial := 0
var control_cue: AudioStreamPlayer
var field_control := false
var damage := preload("res://src/tactical/field_damage.gd").new()
var triage := preload("res://src/tactical/triage.gd").new()
var operation := preload("res://src/tactical/operation.gd").new()
var intel := preload("res://src/tactical/field_intel.gd").new()
var ballistics := preload("res://src/tactical/ballistics.gd").new()
var tactics := preload("res://src/tactical/field_orders.gd").new()
# Optional certified staging provider. Never infer narrow geometry from roads.
var crossing_admission: RefCounted = null
var animation_us := 0
var next_order := 0.0
var _campaign_location := {}

func set_campaign_location(point: Dictionary) -> bool:
	if is_inside_tree() or not point.get("region_id") is String or point.region_id.is_empty():
		return false
	if typeof(point.get("longitude")) not in [TYPE_FLOAT, TYPE_INT] or typeof(point.get("latitude")) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	if not GeographicProjection.is_valid_coordinate(point.longitude, point.latitude):
		return false
	if point.has("territory_id") and (not point.territory_id is String or point.territory_id.is_empty()):
		return false
	_campaign_location = point.duplicate(true)
	return true

var battlefield_half: float = 100.0
var blue_spawn: Vector3 = Vector3(0, 0, 88)
var red_spawn: Vector3 = Vector3(0, 0, -88)
var battlefield_generator: ProceduralBattlefieldGenerator
var terrain_services: TacticalTerrainServices
var procedural_objectives: Array[Vector3] = []
var generation_report: Dictionary = {}
const MAX_UNITS := 320
var unit_limit := MAX_UNITS
var clear_routes := true
var profile := false
var field_step := 0
var tick_us := 0
var reservation_us := 0
var hud_us := 0
var neighborhood := preload("res://src/tactical/field_neighborhood.gd").new()
var camera: Camera3D
var camera_position := Vector3(0, 94, 100)
var camera_yaw := 0.0
var camera_pitch := -1.02
var pan_speed := 44.0
var middle_drag := false
var units: Array = []
var selected: Array = []
var obstacles: Array = []
var navigation: RefCounted
var paused := false
var ended := false
var attack_move_enabled := false
var reinforcement_waves := 3
var time_elapsed := 0.0
var catalog := preload("res://src/tactical/battle_catalog.gd").new()
var rng := RandomNumberGenerator.new()
var host
var direct = preload("res://src/tactical/direct_input.gd").new(self)
var player_steps = preload("res://src/tactical/player_steps.gd").new()
var orders = preload("res://src/tactical/command_mode.gd").new(self)
var hud
var purchases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/purchases.json"))
var dispatch := {}
var _arrival_state := "idle"
var _arrival_count := 0
var _arrival_reason := ""
var eta := 0.0
var selection_box: ColorRect
var drag_start := Vector2.ZERO
var selecting := false
var tracers: Array = []
var tracer_pool: Array[MeshInstance3D] = []
const Entry = preload("res://src/tactical/entry_zone.gd")
var remains := preload("res://src/tactical/field_bodies.gd").new()
var effects := preload("res://src/tactical/field_effects.gd").new()
var dust_timer := 0.0
var objectives: TacticalObjectiveManager
var statistics: TacticalBattleStatistics
var winner_team: int = -1
var reinforcement_cooldown: float = 0.0

func _exit_tree() -> void:
	if orders.actor:
		orders.leave()

func _input(event: InputEvent) -> void:
	if campaign.is_empty() and direct.handle(event):
		get_viewport().set_input_as_handled()

const CORE_FRAME_TELEMETRY := preload("res://src/tactical/core_frame_telemetry.gd")

func _ready() -> void:
	if DisplayServer.get_name()!="headless" and CORE_FRAME_TELEMETRY.FLAG in OS.get_cmdline_user_args():
		var recorder := CORE_FRAME_TELEMETRY.new()
		recorder.field=self
		add_child(recorder)
	get_window().focus_exited.connect(direct.focus.bind(false))
	get_window().focus_entered.connect(direct.focus.bind(true))
	if campaign.is_empty() and get_tree().current_scene==self:
		if map_size=="medium":
			map_size = "sector"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--sector=") and arg.get_slice("=",1) in BattlefieldGeneratorScript.SIZE_HALF:
				map_size = arg.get_slice("=",1)
		if not requested_sector.is_empty():
			map_size = requested_sector
	if not catalog.initialize():
		push_error("Invalid tactical definitions or visual asset contract")
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	add_child(effects)
	rng.seed = map_seed
	_build_world()
	set_local_presentation_active(campaign.is_empty())
	neighborhood.index_obstacles(obstacles,terrain_services.bridge_features)
	navigation = NavigationScript.new()
	navigation.setup(obstacles, battlefield_half, catalog.units, terrain_services)
	if campaign.get("snapshot",{}).is_empty() and campaign.has("terrain_changes"):
		damage.restore(self,campaign.terrain_changes,true)
	if not campaign.is_empty():
		camera_position = Vector3(0,106,blue_spawn.z+32.) if battlefield_half>=1000 else Vector3(0,106,92)
		camera_pitch = -1.02
	else:
		camera_position.z = blue_spawn.z+40 if battlefield_half>=1000 else battlefield_half+34
		paused = true
		feedback = "Plan deployment, then press Space to begin."
	_build_camera()
	_build_ui()
	if DisplayServer.get_name() != "headless" and not "--weather-pilot-off" in OS.get_cmdline_user_args():
		control_cue = AudioStreamPlayer.new()
		control_cue.name = "ControlSwitchCue"
		control_cue.stream = CONTROL_CUE
		control_cue.volume_db = -19.
		add_child(control_cue)
	hud.visible = direct.preferences.get_value("gameplay","hud",true)
	if campaign.is_empty():
		var pause_menu = preload("res://src/ui/session_menu.gd").new()
		pause_menu.setup(self,null,direct.preferences)
		_spawn_armies()
	else:
		var planned := []
		if campaign.snapshot.is_empty():
			var split := int(campaign.blue_count)
			for team in 2:
				var group: Array = campaign.counters.slice(0,split) if team==0 else campaign.counters.slice(split)
				planned.append_array(Entry.positions(self,group,0,team,true))
			if planned.size()!=campaign.counters.size():
				push_error("No complete campaign deployment fits")
				process_mode = Node.PROCESS_MODE_DISABLED
				return
		for i in campaign.counters.size():
			# Saved positions are restored after all tactical IDs exist.
			spawn_campaign_counter(i,planned[i] if planned else Vector3.ZERO)
	_create_operations_systems()
	if not campaign.is_empty() and not campaign.snapshot.is_empty():
		restore_field(campaign.snapshot)
	if LiveCottage.use_for(self) or EstateEntry.estate_eligible(self):
		_stage_live_cottage.call_deferred()

func _stage_live_cottage() -> void:
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	if EstateEntry.estate_eligible(self):
		var entry := EstateEntry.new()
		if entry.prepare_estate(self):
			live_cottage = entry
		return
	var trial := LiveCottage.new()
	if trial.prepare(self):
		live_cottage = trial

func set_local_presentation_active(active: bool) -> void:
	battlefield_generator.landscape.set_weather_active(active)
	if active:
		# Standalone spawn runs later in _ready; foreground entry needs the
		# same staging path without allocating views for parked fields.
		orders.stage_opening_view.call_deferred()
	else:
		orders.clear_staged_view()
		if control_cue:
			control_cue.stop()

func play_control_cue() -> void:
	if control_cue:
		control_cue.play()

func spawn_campaign_counter(i: int, entry := Vector3.INF) -> void:
	if campaign.is_empty() or i!=units.size() or i>=campaign.counters.size():
		return
	var support := i>=int(campaign.get("red_end",campaign.counters.size()))
	var team := 0 if i<int(campaign.blue_count) or support else 1
	if entry==Vector3.INF:
		var slots := Entry.positions(self,[campaign.counters[i]],0,team,true)
		if slots.is_empty():
			return
		entry = slots[0]
	_spawn_unit(team,campaign.counters[i].kind,entry,campaign.counters[i].item)
	if host:
		var owner_slot := team
		var start := 0 if team==0 else int(campaign.blue_count)
		if support:
			owner_slot = 2
			start = int(campaign.red_end)
			while owner_slot+1<campaign.participants.size():
				var prior: Dictionary = host.manager.game_state.formations[campaign.participants[owner_slot]]
				var end := start+preload("res://src/military/engagement.gd").roster(prior).size()
				if i<end:
					break
				start = end
				owner_slot += 1
		var group: Dictionary = host.manager.game_state.formations[campaign.participants[owner_slot]]
		var unit: TacticalUnit = units.back()
		unit.identity = "%s/%s/%d" % [campaign.participants[owner_slot],host.key,i]
		if i-start<group.get("veterans",[]).size():
			preload("res://src/military/veterans.gd").issue(unit,group.veterans[i-start])
		else:
			unit.kit.issue(group.supply)
			unit.medical.dressings = 1 if group.supply>=1500 else 0
			unit.cargo = floori(unit.cargo*minf(1,group.supply/1500.0))
		if support and i==start and unit.kind=="infantry":
			unit.kit.squad += 1
		if not field_control and unit.presentation and unit.presentation.player:
			unit.presentation.player.process_mode = Node.PROCESS_MODE_DISABLED

func _create_operations_systems() -> void:
	objectives = ObjectiveScript.new() as TacticalObjectiveManager
	add_child(objectives)
	objectives.campaign = not campaign.is_empty()
	objectives.setup(procedural_objectives)
	objectives.battle_decided.connect(_on_objective_victory)
	statistics = StatisticsScript.new() as TacticalBattleStatistics

func _on_objective_victory(winner: int) -> void:
	if ended:
		return
	winner_team = winner
	ended = true

func _build_world() -> void:
	battlefield_generator = BattlefieldGeneratorScript.new() as ProceduralBattlefieldGenerator
	battlefield_generator.clear_routes = clear_routes
	battlefield_generator.crop_date = int(campaign.get("seed",0))
	var site: Dictionary = campaign.get("snapshot",{}).get("terrain_changes",campaign.get("terrain_changes",{}))
	battlefield_generator.restore_layout(campaign.get("snapshot",{}),site)
	battlefield_generator.saved_weather = site.get("weather",{})
	var result: Dictionary = battlefield_generator.generate(self, map_size, map_biome, map_seed, strategic_region_metadata, _campaign_location)
	obstacles = result.get("obstacles", [])
	battlefield_half = float(result.get("half_extent", 100.0))
	terrain_services = result.get("terrain_services") as TacticalTerrainServices
	blue_spawn = result.get("blue_spawn", Vector3(0, 0, battlefield_half - 12.0))
	red_spawn = result.get("red_spawn", Vector3(0, 0, -battlefield_half + 12.0))
	if battlefield_half>=1000:
		blue_spawn.z = battlefield_half-48.
		red_spawn.z = -blue_spawn.z
		blue_spawn.y = terrain_height_at(blue_spawn)
		red_spawn.y = terrain_height_at(red_spawn)
	procedural_objectives = result.get("objective_positions", [])
	generation_report = result.get("report", {})
func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "FreeRTSCamera"
	camera.current = true
	camera.fov = 57.0
	camera.near = 0.1
	camera.far = maxf(700,battlefield_half*4)
	add_child(camera)
	_update_camera()

func _update_camera() -> void:
	camera.global_position = camera_position
	camera.rotation = Vector3(camera_pitch, camera_yaw, 0.0)

func switch_sector(key: String) -> void:
	if campaign.is_empty() and get_tree().current_scene==self and time_elapsed==0 and paused and dispatch.is_empty():
		requested_sector = key
		get_tree().reload_current_scene()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = preload("res://src/ui/field_hud.gd").new()
	layer.add_child(hud)
	hud.setup(self)
	selection_box = ColorRect.new()
	selection_box.color = Color(0.25, 0.65, 1.0, 0.22)
	selection_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection_box.visible = false
	layer.add_child(selection_box)

func _spawn_armies() -> void:
	var infantry_count: int = 10 if map_size == "small" else (16 if map_size == "medium" else (22 if map_size == "large" else 28))
	var vehicle_count: int = 2 if map_size == "small" else (4 if map_size == "medium" else (6 if map_size == "large" else 8))
	var group := wave_members(infantry_count,vehicle_count)
	var blue := Entry.positions(self,group,0,0,true)
	var red := Entry.positions(self,group,0,1,true)
	if blue.is_empty() or red.is_empty():
		push_error("No complete deployment fits")
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	for i in group.size():
		_spawn_unit(0,group[i].kind,blue[i])
		_spawn_unit(1,group[i].kind,red[i])

func wave_members(foot: int, armor: int) -> Array:
	var group := []
	for i in foot+armor:
		group.append({"kind":"infantry" if i<foot else "vehicle"})
	return group

func _spawn_unit(team: int, kind: String, position: Vector3, item := "") -> void:
	if units.size() >= unit_limit:
		return
	var unit := UnitScript.new() as TacticalUnit
	add_child(unit)
	position.y = terrain_services.elevation_at(position)
	unit.global_position = position
	unit.autonomy = 2 if team==1 or not campaign.is_empty() else clampi(int(direct.preferences.get_value("gameplay","autonomy",0)),0,2)
	unit.task = "Deploy" if unit.autonomy else "Hold"
	unit.setup(team, kind, map_seed + units.size() * 19, units.size() + 1, catalog.equipment.get(item,catalog.units[kind]))
	if kind=="infantry":
		var last := 0
		var count := 0
		for member in units:
			if member.kind!=kind or member.team!=team or member.kit.squad<last:
				continue
			if member.kit.squad>last:
				last = member.kit.squad
				count = 0
			count += 1
		unit.kit.squad = last+1 if last==0 or count>=6 else last
	unit.damaged_visual.connect(effects.impact)
	unit.unit_destroyed.connect(_unit_destroyed)
	units.append(unit)
	if team==1:
		unit.hide()

func _unit_destroyed(unit: TacticalUnit) -> void:
	if unit.carrier>0:
		var truck = units[unit.carrier-1]
		if truck.kit.vehicle.tracked:
			var slot: int = truck.kit.vehicle.crew.find(unit.tactical_id)
			if slot>=0:
				truck.kit.vehicle.crew[slot] = 0
		unit.carrier = 0
	if unit.kit.spec.has("seats") or unit.kit.item=="main_battle_tank":
		Carriers.unload(self,unit,true)
	if orders.actor==unit:
		orders.leave()
	release_slot(units.find(unit))
	selected.erase(unit)
	unit.select(false)
	operation.next = minf(operation.next,time_elapsed+1.)
	if statistics != null:
		statistics.record_loss(unit.team, unit.kind)

# Synchronized presentation only. Render frames may move the camera but do
# not age pending local world cues while the battle simulation is paused.
var presentation_has_view := false
var presentation_had_pause := false
var presentation_had_direct := false
var shared_streak_mesh: ArrayMesh
var shared_streak_paint: Array[StandardMaterial3D] = []

func _sync_effect_view() -> void:
	var presenting := campaign.is_empty() or field_control
	var direct_view: bool = orders.actor != null and orders.first_person
	if not presenting or ended:
		if presentation_has_view:
			effects.clear_view_effects(true)
			for item in tracers:
				item.node.hide()
				tracer_pool.append(item.node)
			tracers.clear()
		presentation_has_view = false
		return
	if not presentation_has_view or paused != presentation_had_pause or direct_view != presentation_had_direct:
		effects.clear_view_effects()
	presentation_has_view = true
	presentation_had_pause = paused
	presentation_had_direct = direct_view

func _process(dt: float) -> void:
	_sync_effect_view()
	if not campaign.is_empty() and not field_control:
		return
	if orders.actor:
		direct.sync()
		if direct.captured:
			orders.camera_step(dt)
		_refresh(dt)
		return
	var forward := -camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := camera.global_basis.x
	right.y = 0.0
	right = right.normalized()
	var movement := Vector3.ZERO
	if direct.allows_rts_camera_key(KEY_W) and Input.is_key_pressed(KEY_W): movement += forward
	if direct.allows_rts_camera_key(KEY_S) and Input.is_key_pressed(KEY_S): movement -= forward
	if direct.allows_rts_camera_key(KEY_D) and Input.is_key_pressed(KEY_D): movement += right
	if direct.allows_rts_camera_key(KEY_A) and Input.is_key_pressed(KEY_A): movement -= right
	var mouse := get_viewport().get_mouse_position()
	var size := get_viewport().get_visible_rect().size
	if not selecting and not middle_drag and mouse.x >= 0 and mouse.y >= 0 and mouse.x <= size.x and mouse.y <= size.y:
		if mouse.x < 18: movement -= right
		if mouse.x > size.x - 18: movement += right
		if mouse.y < 18: movement += forward
		if mouse.y > size.y - 18: movement -= forward
	if movement.length_squared() > 0.0:
		camera_position += movement.normalized() * maxf(pan_speed,camera_position.y*.97) * (2.0 if direct.allows_rts_camera_key(KEY_SHIFT) and Input.is_key_pressed(KEY_SHIFT) else 1.0) * dt
	if direct.allows_rts_camera_key(KEY_Q) and Input.is_key_pressed(KEY_Q): camera_yaw += dt
	if direct.allows_rts_camera_key(KEY_E) and Input.is_key_pressed(KEY_E): camera_yaw -= dt
	camera_position.y = clampf(camera_position.y,18.0,minf(1900,battlefield_half*2))
	camera_position.x = clampf(camera_position.x, -battlefield_half-48, battlefield_half+48)
	camera_position.z = clampf(camera_position.z, -battlefield_half-48, battlefield_half+48)
	_update_camera()
	_refresh(dt)

func _refresh(dt: float) -> void:
	var started := Time.get_ticks_usec() if profile else 0
	hud.refresh(dt)
	if profile:
		hud_us += Time.get_ticks_usec()-started

func _clean_tracers(dt: float) -> void:
	for i in range(tracers.size()-1,-1,-1):
		var item: Dictionary = tracers[i]
		item.time -= dt
		if item.time<=0:
			if item.surface!="":
				if item.cannon:
					effects.shell_hit(item.end,damage.material_at(self,item.end,item.surface),-item.delta.normalized(),item.fatal)
				else:
					effects.bullet_hit(item.end,item.surface,-item.delta.normalized())
			item.node.hide()
			tracer_pool.append(item.node)
			tracers.remove_at(i)
		else:
			_draw_streak(item)

func reinforcement_status() -> Dictionary:
	if ended or not campaign.is_empty():
		return {"state":"idle","count":0,"eta":0.,"reason":""}
	return {"state":_arrival_state,"count":_arrival_count,"eta":maxf(0.,eta) if _arrival_state=="pending" else 0.,"reason":_arrival_reason}

func _set_arrival(state: String, count: int, reason := "") -> void:
	_arrival_state=state
	_arrival_count=count
	_arrival_reason=reason

func purchase(category: String, title: String) -> bool:
	var offer: Dictionary = purchases.get(category,{}).get(title,{})
	if ended or not campaign.is_empty() or not dispatch.is_empty() or offer.is_empty():
		return false
	if offer.has("item") and not catalog.equipment.has(offer.item):
		return false
	if units.size()+offer.count>unit_limit or not catalog.units.has(offer.kind) or not objectives.spend(0,offer.cost):
		return false
	dispatch = offer.duplicate()
	_set_arrival("pending",offer.count)
	eta = offer.delay
	return true

func _deliver(dt: float) -> void:
	if dispatch.is_empty():
		return
	eta -= dt
	if eta>0:
		return
	var group := []
	group.resize(dispatch.count)
	group.fill(dispatch)
	var slots := Entry.positions(self,group,0,0,false,true)
	if slots.size()!=group.size() or slots.any(func(p: Vector3): return not p.is_finite()):
		eta = 1.
		_set_arrival("blocked",dispatch.count,"entry_clearance_retry")
		feedback = "Entry blocked / waiting for room"
		return
	var fresh := 1
	if dispatch.kind=="infantry" and dispatch.count>1:
		for member in units:
			if member.team==0:
				fresh = maxi(fresh,member.kit.squad+1)
	for i in int(dispatch.count):
		_spawn_unit(0,dispatch.kind,slots[i],dispatch.get("item",""))
		if dispatch.kind=="infantry" and dispatch.count>1:
			units.back().kit.squad = fresh
	statistics.record_reinforcement(0)
	_set_arrival("arrived",dispatch.count)
	dispatch = {}
	feedback = "Arrived at south deployment zone"

func _physics_process(dt: float) -> void:
	var started := Time.get_ticks_usec() if profile else 0
	_step_field(dt)
	if profile:
		tick_us += Time.get_ticks_usec()-started

func _step_field(dt: float) -> void:
	_sync_effect_view()
	if paused or ended:
		return
	if time_elapsed==0.0 and feedback.begins_with("Plan"):
		feedback = ""
	reinforcement_cooldown = maxf(0.0, reinforcement_cooldown - dt)
	effects.advance(dt)
	if campaign.is_empty() or field_control:
		_clean_tracers(dt)
	remains.advance(dt)
	dust_timer -= dt
	var raise_dust := dust_timer <= 0
	if raise_dust:
		dust_timer = 0.24
	if orders.actor:
		orders.poll()
	time_elapsed += dt
	_deliver(dt)
	neighborhood.rebuild(units)
	triage.advance(self)
	intel.advance(self)
	if not campaign.is_empty():
		operation.tick(self)
	if time_elapsed+.000001>=next_order:
		var slices := tactics.slices_for(battlefield_half,units.size())
		next_order = time_elapsed+.5/slices
		tactics.advance(self,slices)
	var presenting := campaign.is_empty() or field_control
	if presenting:
		damage.present(self)
	var cleanup := Time.get_ticks_usec() if profile else 0
	navigation.cleanup_reservations(time_elapsed)
	if profile:
		reservation_us += Time.get_ticks_usec()-cleanup
	if objectives != null:
		objectives.tick(dt, units)
		if ended:
			return
	field_step += 1
	ballistics.advance(self,dt)
	if crossing_admission:
		crossing_admission.tick(units,dt)
	for u in units:
		if u.deployed():
			var nav_grid: AStarGrid2D = navigation.grids.get(u.kind, navigation.grids.get("infantry"))
			u.tick(dt, units, nav_grid, obstacles, battlefield_half, self, neighborhood)
			if u.kind=="vehicle" and u.velocity.is_zero_approx():
				u.kit.vehicle.speed = 0.
			if presenting and u.presentation and u.alive:
				var start := Time.get_ticks_usec()
				u.presentation.advance(u.velocity, dt)
				animation_us += Time.get_ticks_usec()-start
				if u.visible and raise_dust and u.kind=="vehicle" and u.velocity.length_squared()>12:
					effects.dust(u.global_position-u.velocity.normalized()*2.6+Vector3.UP*0.3,u.velocity)
			if u.shelter>=0 and not u.seated:
				_check_entry(u)
	if orders.actor:
		player_steps.advance(self,orders.actor)
	var blue := 0
	var red := 0
	for u in units:
		if u.carrier>0:
			u.position = units[u.carrier-1].position
		if u.alive:
			if u.team == 0: blue += 1
			else: red += 1
	if not campaign.is_empty():
		operation.resolve(self)
		if not ended and FirstBattle.applies(campaign) and time_elapsed >= FirstBattle.DURATION and not operation.retreat.has(true):
			var point := FirstBattle.target(objectives.objectives)
			winner_team = int(point.get("owner",-1))
			ended = true
	elif blue == 0 or red == 0:
		winner_team = -1 if blue == red else (0 if red == 0 else 1)
		ended = true

func _unhandled_input(event: InputEvent) -> void:
	if not campaign.is_empty():
		if not field_control or (event is InputEventKey and event.keycode in [KEY_SPACE,KEY_F,KEY_F5]):
			return
	if orders.actor:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9 and (event.ctrl_pressed or event.shift_pressed):
			if not event.alt_pressed and not event.meta_pressed and event.ctrl_pressed != event.shift_pressed:
				var slot: int = event.keycode - KEY_1 + 1
				if event.ctrl_pressed:
					hud.assign_control_group(slot)
				else:
					hud.recall_control_group(slot)
				get_viewport().set_input_as_handled()
			return
		match event.keycode:
			KEY_SPACE: paused = not paused
			KEY_F9: triage.prioritize(self,_ground_at(get_viewport().get_mouse_position()))
			KEY_F7:
				if not campaign.is_empty():
					if operation.retreat[0]:
						operation.cancel(self)
					else:
						operation.automatic = not operation.automatic
			KEY_F6:
				if not orders.actor and not selected.is_empty():
					tactics.set_mode(self,(selected[0].autonomy+1)%3)
				else:
					feedback = "Select units in RTS view"
			KEY_F8: cycle_formation()
			KEY_B: boarding = not boarding
			KEY_X: evacuate()
			KEY_G: attack_move_enabled = not attack_move_enabled
			KEY_H: _cycle_stance()
			KEY_F: _reinforce()
			KEY_F5: get_tree().reload_current_scene()
			_: orders.command(event.keycode)
	if orders.actor:
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_MIDDLE:
			middle_drag = mouse.pressed
			return
		if mouse.button_index == MOUSE_BUTTON_WHEEL_UP and mouse.pressed:
			camera_position += -camera.global_basis.z * maxf(6,camera_position.y*.13)
			return
		if mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse.pressed:
			camera_position += camera.global_basis.z * maxf(6,camera_position.y*.13)
			return
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.pressed:
				selecting = true
				drag_start = mouse.position
				selection_box.visible = true
			elif selecting:
				selecting = false
				selection_box.visible = false
				_select_units(mouse.position)
		elif mouse.button_index == MOUSE_BUTTON_RIGHT and mouse.pressed:
			_order_units(mouse.position)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if middle_drag:
			var right := camera.global_basis.x
			var forward := -camera.global_basis.z
			right.y = 0
			forward.y = 0
			camera_position -= right.normalized() * motion.relative.x * 0.18
			camera_position += forward.normalized() * motion.relative.y * 0.18
		elif selecting:
			var pos := motion.position
			selection_box.position = Vector2(minf(pos.x, drag_start.x), minf(pos.y, drag_start.y))
			selection_box.size = (pos - drag_start).abs()

func _select_units(end: Vector2) -> void:
	hud.clear_order_receipt()
	for u in selected: u.select(false)
	selected.clear()
	var low := Vector2(minf(end.x, drag_start.x), minf(end.y, drag_start.y))
	var high := Vector2(maxf(end.x, drag_start.x), maxf(end.y, drag_start.y))
	if end.distance_to(drag_start) < 7:
		var best := 26.0
		var chosen: TacticalUnit = null
		for u in units:
			if not u.deployed() or u.team != 0 or camera.is_position_behind(u.global_position): continue
			var dist := camera.unproject_position(u.global_position + Vector3.UP).distance_to(end)
			if dist < best:
				best = dist
				chosen = u
		if chosen != null:
			selected.append(chosen)
			chosen.select(true)
	else:
		for u in units:
			if not u.deployed() or u.team != 0 or camera.is_position_behind(u.global_position): continue
			var screen := camera.unproject_position(u.global_position + Vector3.UP)
			if screen.x >= low.x and screen.x <= high.x and screen.y >= low.y and screen.y <= high.y:
				selected.append(u)
				u.select(true)

func _ground_at(mouse: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	if direction.y>=-0.001:
		return Vector3.INF
	var low := 0.0
	var high := camera.far
	for i in 20:
		var mid := (low+high)*0.5
		var p := origin+direction*mid
		if p.y>terrain_height_at(p):
			low = mid
		else:
			high = mid
	var point := origin+direction*high
	return point if high<camera.far and maxf(absf(point.x),absf(point.z))<=battlefield_half else Vector3.INF

func _order_units(mouse: Vector2) -> void:
	if selected.is_empty() or ended: return
	hud.clear_order_receipt()
	if Input.is_key_pressed(KEY_CTRL):
		var aim := _ground_at(mouse)
		var accepted := 0
		for gun in selected:
			if ballistics.mission(self,gun,aim,Input.is_key_pressed(KEY_SHIFT)):
				accepted += 1
		feedback = "%d support rounds away" % accepted if accepted else "Need active Dragoon, ammo and observed target in range"
		return
	if boarding:
		boarding = false
		var nearest := -1
		var distance := 46.0
		for i in obstacles.size():
			var item: Dictionary = obstacles[i]
			if not item.has("garrison") or item.destroyed or camera.is_position_behind(item.position):
				continue
			var d := camera.unproject_position(item.position+Vector3.UP*3).distance_to(mouse)
			if d<distance:
				distance = d
				nearest = i
		var counts := {}
		for unit: TacticalUnit in selected:
			var result := _building_entry_result(nearest,unit.tactical_id-1)
			counts[result]=int(counts.get(result,0))+1
		feedback=""
		hud.publish_building_entry_receipt(counts,selected.size())
		return
	var enemy: TacticalUnit = null
	var best := 25.0
	for u in units:
		if not u.deployed() or u.team != 1 or not intel.observed(0,u) or camera.is_position_behind(u.global_position): continue
		var dist := camera.unproject_position(u.global_position + Vector3.UP).distance_to(mouse)
		if dist < best:
			best = dist
			enemy = u
	if enemy == null and Input.is_key_pressed(KEY_SHIFT):
		var aim := _ground_at(mouse)
		if aim.is_finite():
			for u in selected:
				if not paused and u.kind=="vehicle" and u.position.distance_to(aim)<=u.weapon_range:
					u.fire_at_point(aim+Vector3.UP,self,obstacles)
			feedback = "Resume before firing" if paused else "Area fire / requires range and loaded gun"
		return
	if enemy != null:
		for u in selected:
			if not u.seated and u.position.distance_to(enemy.position)>u.weapon_range:
				var path := replan_unit_route(u.position,enemy.position,u.kind,u.tactical_id)
				u.order_move(path,true)
			u.target = enemy
		_show_order_marker(enemy.global_position, Color(1.0, 0.18, 0.12, 0.75))
		return
	var point := _ground_at(mouse)
	if not point.is_finite():
		var retained := selected.filter(func(u): return u.deployed() and u.path_index<u.path.size()).size()
		feedback=""
		hud.publish_move_receipt(0,selected.size(),PackedVector3Array(),retained,"No ground")
		return
	var marker_color := Color(0.2,0.75,1.0,0.75) if not attack_move_enabled else Color(1.0,0.72,0.15,0.75)
	var plan := GroupNavigation.plan(self,point)
	var accepted: int=plan.accepted.size()
	var confirmed := PackedVector3Array()
	var marker_at := Vector3.INF
	var nearest_endpoint_sq := INF
	var replaced := {}
	for row: Dictionary in plan.accepted:
		replaced[row.unit.tactical_id]=true
		var unit: TacticalUnit=row.unit
		# Keep the old order/booking until a replacement path is accepted.
		release_slot(unit.tactical_id-1)
		unit.assigned_lane=row.lane
		unit.formation_compressed=plan.compressed
		unit.intent=row.goal
		unit.task="Advance"
		unit.order_move(navigation.reserve_route(unit.tactical_id,row.path,unit.speed,time_elapsed),attack_move_enabled)
		var final: Vector3=row.path.back()
		var delta := Vector2(final.x-point.x,final.z-point.z).length_squared()
		if delta<nearest_endpoint_sq:
			marker_at=final
			nearest_endpoint_sq=delta
		if hud.show_move_endpoints and confirmed.size()<hud.Clarity.ENDPOINT_LIMIT:
			final.y=terrain_height_at(final)+.20
			confirmed.append(final)
	feedback=""
	var retained := 0
	for unit: TacticalUnit in selected:
		if unit.deployed() and not replaced.has(unit.tactical_id) and unit.path_index<unit.path.size():
			retained+=1
	var note := ""
	if accepted>0 and plan.compressed and orders.formation_mode!=GroupNavigation.Formation.AUTO:
		note = "%s narrowed to fit this route" % GroupNavigation.FORMATION_NAMES[orders.formation_mode]
	hud.publish_move_receipt(accepted,selected.size()-accepted,confirmed,retained,"No route",note)
	if marker_at.is_finite():
		var paint := marker_color if accepted==selected.size() else Color(1.0,.83,.37,.78)
		clarity_marker=_show_order_marker(marker_at,paint,true)

func cycle_formation() -> void:
	if orders.actor or ended or selected.size()<2:
		return
	hud.clear_order_receipt()
	orders.formation_mode = (orders.formation_mode+1)%GroupNavigation.FORMATION_NAMES.size()
	feedback = "Next move / "+GroupNavigation.FORMATION_NAMES[orders.formation_mode]
	hud.sync_formation()

func clear_move_marker() -> void:
	if is_instance_valid(clarity_marker):
		clarity_marker.hide()
		clarity_marker.queue_free()
	clarity_marker=null

func _cycle_stance() -> void:
	if selected.is_empty(): return
	for u in selected:
		u.stance = (u.stance + 1) % 3
	print("Stance: ", ["Hold", "Return fire", "Fire at will"][selected[0].stance])

func _set_stance(stance: int) -> void:
	for u in selected:
		u.stance = stance

func replan_unit_route(from: Vector3, to: Vector3, kind: String, unit_id: int = 0, _lane: int = 0) -> Array[Vector3]:
	var u = units[unit_id-1] if unit_id>0 and unit_id<=units.size() else null
	var risk: Dictionary = tactics.risks[u.team] if u and u.autonomy>0 else {}
	var route: Array[Vector3] = navigation.route(from,to,kind,0,1,risk)
	if unit_id<=0 or route.is_empty():
		return route
	return navigation.reserve_route(unit_id,route,catalog.units[kind].movement_speed,time_elapsed)

# A recovery retry must not use the general planner's nearby endpoint
# fallback. Keep the old path and claims until the exact route is ready.
func replan_ground_order(from: Vector3, to: Vector3, kind: String, unit_id: int, _lane: int) -> Array[Vector3]:
	var grid: AStarGrid2D = navigation.grids.get(kind)
	var finish: Vector2i = navigation.to_cell(to)
	if unit_id<1 or unit_id>units.size() or grid==null or not grid.region.has_point(finish) or grid.is_point_solid(finish):
		return []
	var u: TacticalUnit = units[unit_id-1]
	var risk: Dictionary = tactics.risks[u.team] if u.autonomy>0 else {}
	var route: Array[Vector3] = navigation.route(from,to,kind,0,1,risk)
	if route.is_empty():
		if navigation.to_cell(from)!=finish:
			return []
	elif navigation.to_cell(route.back())!=finish:
		return []
	if route.is_empty() or not route.back().is_equal_approx(to):
		route.append(to)
	else:
		route[route.size()-1] = to
	return navigation.reserve_route(unit_id,route,u.speed,time_elapsed)

func release_route_reservation(unit_id: int) -> void:
	navigation.release_unit(unit_id)

func doorway_point(item: Dictionary, door: int) -> Vector3:
	var offset: Vector3 = item.garrison.entrances[door]
	offset.y = 0
	var p: Vector3 = item.position+offset.normalized()*(item.radius+3.0)
	p.y = terrain_height_at(p)
	return p

const IngressClearance := preload("res://src/tactical/native_garrison_clearance.gd")

func enter_building(index: int, id: int) -> bool:
	return _building_entry_result(index,id)==&"accepted"

func _building_entry_result(index: int, id: int) -> StringName:
	if ended or id<0 or id>=units.size():
		return &"unavailable"
	if index<0 or index>=obstacles.size():
		return &"no_building"
	var u: TacticalUnit = units[id]
	var item: Dictionary = obstacles[index]
	if not item.has("garrison") or item.destroyed:
		return &"no_building"
	if not u.deployed() or u.possessed:
		return &"unavailable"
	if u.kind!="infantry":
		return &"vehicle"
	if u.shelter>=0:
		return &"assigned"
	var garrison = item.garrison
	# Do not disclose an opposing occupant through the command result.
	if not garrison.occupants.is_empty() and not garrison.occupants.values().has(u.team):
		return &"no_approach"
	if garrison.occupants.size()>=garrison.capacity:
		return &"full"
	var best := INF
	var selected_door := -1
	var route: Array[Vector3] = []
	var probe := IngressClearance.probe_for(u)
	if probe==null:
		return &"no_approach"
	var world := get_world_3d().direct_space_state
	for door in garrison.entrances.size():
		if door==garrison.blocked:
			continue
		var p := doorway_point(item,door)
		var distance := u.position.distance_to(p)
		if maxf(absf(p.x),absf(p.z))>battlefield_half-2 or distance>=best:
			continue
		var path: Array[Vector3] = navigation.route(u.position,p,u.kind)
		if path.is_empty() and distance>4.:
			continue
		# Keep the route grid for long distance; prove only its final
		# short approach against real geometry before buying capacity.
		var tail: Vector3 = u.position if path.is_empty() else path.back()
		tail.y=terrain_height_at(tail)+.08
		if not IngressClearance.clear_static(world,probe,tail,p+Vector3.UP*.08):
			continue
		best = distance
		selected_door = door
		route = path
		route.append(p)
	if selected_door<0 or not reserve_slot(index,id,selected_door):
		return &"no_approach"
	# Only a committed entry replaces the previous move's reservation.
	release_route_reservation(id+1)
	u.doorway = selected_door
	u.shelter = index
	u.order_move(route,false)
	return &"accepted"

func _check_entry(u: TacticalUnit) -> void:
	if u.shelter<0 or u.shelter>=obstacles.size():
		return
	var item: Dictionary = obstacles[u.shelter]
	if not item.has("garrison"):
		_leave(u.tactical_id-1)
		return
	var slot: int = item.garrison.occupants.keys().find(u.tactical_id-1)
	if slot<0 or item.destroyed or u.doorway==item.garrison.blocked or u.doorway<0 \
			or u.doorway>=item.garrison.entrances.size() or item.garrison.openings.is_empty():
		item.garrison.release(u.tactical_id-1)
		_leave(u.tactical_id-1)
		return
	var anchor := doorway_point(item,u.doorway)
	if u.position.distance_to(anchor)>3.5 or u.suppression>0.8:
		return
	var probe := IngressClearance.probe_for(u)
	if not IngressClearance.clear_static(get_world_3d().direct_space_state,probe,u.position,anchor+Vector3.UP*.08):
		return
	u.seated = true
	if u.presentation:
		u.presentation.position.y = -1.38
		u.presentation.flag.hide()
	u.collision_layer = 0
	u.collision_mask = 0
	u.position = item.position+item.garrison.openings[slot%item.garrison.openings.size()]
	u.path.clear()
	u.path_index = 0
	u.velocity = Vector3.ZERO
	release_route_reservation(u.tactical_id)

func evacuate() -> void:
	hud.clear_order_receipt()
	var ordered: Array = selected.filter(func(unit): return is_instance_valid(unit))
	ordered.sort_custom(func(a: TacticalUnit,b: TacticalUnit): return a.tactical_id<b.tactical_id)
	var placed: Array[Vector3] = []
	var blocked := 0
	for unit: TacticalUnit in ordered:
		if unit.possessed or not unit.deployed() or unit.shelter<0 or unit.shelter>=obstacles.size():
			continue
		var id := unit.tactical_id-1
		if not unit.seated:
			release_slot(id)
			continue
		var item: Dictionary = obstacles[unit.shelter]
		if not item.has("garrison") or not item.garrison.occupants.has(id):
			continue
		var position := preload("res://src/tactical/garrison_exit.gd").pick(self,item,unit,placed)
		if not position.is_finite():
			blocked+=1
			continue
		if item.garrison.release(id):
			placed.append(position)
			_leave(id,position)
	if blocked>0 or not placed.is_empty():
		building_feedback_serial += 1
	if blocked>0:
		feedback="Exit blocked / %d still inside" % blocked
	elif not placed.is_empty():
		feedback="Evacuated / %d out" % placed.size()

func _leave(id: int, exit := Vector3.INF) -> void:
	var u: TacticalUnit = units[id]
	if u.shelter<0:
		return
	if u.alive:
		if u.seated:
			u.position = exit if exit.is_finite() else doorway_point(obstacles[u.shelter],u.doorway)
			if u.presentation:
				u.presentation.position.y = 0
				u.presentation.flag.show()
			u.collision_layer = 2 if u.team==0 else 4
			u.collision_mask = 7
		u.path.clear()
		u.move_goal = u.position
		u.path_index = 0
	u.shelter = -1
	u.seated = false

func reserve_slot(index: int, id: int, entrance: int) -> bool:
	if index<0 or index>=obstacles.size() or not obstacles[index].has("garrison"):
		return false
	if id<0 or id>=units.size() or not units[id].deployed() or units[id].kind!="infantry":
		return false
	for obstacle in obstacles:
		if obstacle.has("garrison") and obstacle.garrison.occupants.has(id):
			return false
	return obstacles[index].garrison.reserve(id,units[id].team,entrance)

func release_slot(id: int) -> void:
	for obstacle in obstacles:
		if obstacle.has("garrison") and obstacle.garrison.release(id):
			_leave(id)
			return

func damage_structure(index: int, amount: int, show_effect := true, hit := Vector3.INF) -> Array:
	if index<0 or index>=obstacles.size() or not obstacles[index].has("garrison"):
		return []
	var item: Dictionary = obstacles[index]
	if amount>0 and live_cottage:
		live_cottage.retire(item.node)
	if not item.has("quadrant") and hit.is_finite():
		var local: Vector3 = item.node.to_local(hit)
		item.quadrant = Vector2(-1 if local.x<0 else 1,-1 if local.z<0 else 1)
	var slots = item.garrison
	var released: Array = slots.damage(amount)
	if amount>0 and slots.integrity>0:
		preload("res://src/tactical/structure_damage.gd").apply(obstacles[index],effects if show_effect and not paused else null)
		if item.has("pieces"):
			navigation.refresh_blocker(item,obstacles)
			if slots.blocked>=0 and not item.has("pile"):
				item.pile = true
				var pile = item.node.get_node("Spall")
				damage.barrier(self,pile.global_position,1.12,"rubble")
	if slots.integrity==0:
		for id in released:
			if units[id].seated:
				units[id].suppression = 1
			_leave(id)
		notify_structure_destroyed(index,show_effect)
	return released

func notify_structure_destroyed(obstacle_index: int, show_effect := true) -> void:
	if obstacle_index < 0 or obstacle_index >= obstacles.size():
		return
	var obstacle: Dictionary = obstacles[obstacle_index]
	if obstacle.get("destroyed",false):
		return
	obstacle.destroyed = true
	if live_cottage:
		live_cottage.retire(obstacle.node)
	if obstacle.has("garrison"):
		for id in obstacle.garrison.damage(100):
			_leave(id)
		terrain_services.cover_features.erase(obstacle.cover)
		var debris := preload("res://assets/models/buildings/bld_historic_rubble_v01.glb").instantiate()
		var shell: Node3D = obstacle.node
		var bounds: BoxShape3D = shell.find_children("*","CollisionShape3D",false,false)[0].shape
		preload("res://src/tactical/generation/surface_library.gd").structure(debris,"ruin")
		if show_effect and not paused:
			effects.burst(shell.global_position+Vector3.UP*1.5,true)
		debris.name = "Ruins"
		debris.scale = Vector3(bounds.size.x/8,1,bounds.size.z/8)
		shell.get_parent().add_child(debris,true)
		debris.global_transform = Transform3D(shell.global_basis.scaled(debris.scale),shell.global_position)
		if not obstacle.has("pile"):
			# Direct destruction and reloaded ruins retain the same low obstacle
			# as a corner that previously collapsed in two stages.
			var corner: Vector2 = obstacle.get("quadrant",Vector2.ONE)
			var at := shell.to_global(bounds.size*Vector3(.12*corner.x,0,.46*corner.y))
			var pile := preload("res://src/tactical/structure_damage.gd").scatter(shell.get_meta("architecture","brick"))
			pile.scale = Vector3.ONE*1.58
			pile.rotation.y = shell.global_rotation.y
			damage.barrier(self,at,1.12,"rubble",pile)
		else:
			shell.get_node("Spall").reparent(shell.get_parent(),true)
		shell.hide()
		obstacle.node.set_deferred("collision_layer",0)
		obstacle.node.set_deferred("collision_mask",0)
	navigation.remove_blocker(obstacle,obstacles)

func terrain_height_at(position: Vector3) -> float:
	return terrain_services.elevation_at(position) if terrain_services != null else 0.0

func terrain_movement_multiplier(position: Vector3, kind: String) -> float:
	var base := terrain_services.movement_multiplier(position, kind) if terrain_services != null else 1.0
	if damage.craters and terrain_services.relief.samples.has(terrain_services.relief.cell(position)):
		var rough: float = terrain_services._slope_at(position)
		return base*clampf(1.-rough*(.45 if kind=="infantry" else .8),.28,1.)
	return base

# ACCURACY_COVER_MODEL_V2
func target_cover_accuracy_multiplier(
	target_position: Vector3,
	attacker_position: Vector3
) -> float:
	if terrain_services == null:
		return 1.0

	var incoming_direction: Vector3 = (
		attacker_position - target_position
	)

	var cover_multiplier: float = float(
		terrain_services.directional_cover(
			target_position,
			incoming_direction
		)
	)

	return clampf(
		cover_multiplier,
		0.05,
		1.0
	)

func battlefield_generation_summary() -> Dictionary:
	return generation_report.duplicate(true)
func _reinforce() -> void:
	if not campaign.is_empty() or not dispatch.is_empty() or paused or ended or objectives == null or reinforcement_cooldown > 0.0:
		return
	var wave := catalog.wave
	if units.size() + wave.infantry + wave.vehicles > unit_limit:
		return
	var group := wave_members(wave.infantry,wave.vehicles)
	var slots := Entry.positions(self,group,0,0,false,true)
	if slots.size()!=group.size() or slots.any(func(p: Vector3): return not p.is_finite()):
		_set_arrival("blocked",group.size(),"entry_clearance_not_queued")
		feedback = "Entry blocked / wave not ordered"
		return
	if not objectives.spend(0, wave.cost):
		return
	reinforcement_cooldown = wave.cooldown
	_set_arrival("arrived",group.size())
	for i in group.size():
		_spawn_unit(0,group[i].kind,slots[i])
	if statistics != null:
		statistics.record_reinforcement(0)

func _show_order_marker(position: Vector3, color: Color, terrain_aligned := false) -> TacticalOrderMarker:
	var marker := OrderMarkerScript.new() as TacticalOrderMarker
	add_child(marker)
	marker.global_position = Vector3(position.x,0.12+(terrain_height_at(position) if terrain_aligned else 0.),position.z)
	marker.setup(color)
	return marker

const CloseWeapon = preload("res://src/tactical/arm_view.gd")

func show_tracer(start: Vector3, end: Vector3, _team: int, weapon := "", shot := 1, surface := "", fatal := false, shooter = null) -> void:
	if not campaign.is_empty() and not field_control:
		return
	if shooter and _team==1 and not intel.observed(0,shooter):
		return
	var cannon := weapon=="tank_gun_120mm"
	var rifle := weapon in ["service_rifle","sidearm"]
	if effects and (cannon or rifle) and DisplayServer.get_name()!="headless":
		if rifle and shooter:
			var port: Vector3 = start.lerp(shooter.position+Vector3.UP*1.32,.62)
			if orders.actor==shooter and orders.first_person and orders.view is CloseWeapon:
				start = orders.view.muzzle.global_position
				port = orders.view.port.global_position
			elif shooter.presentation and shooter.presentation.motion:
				port = shooter.presentation.motion.port.global_position
			var quiet: bool = weapon=="service_rifle" and shooter.kit.package.get("suppressed",false)
			effects.firearm(start,start.direction_to(end),port,weapon,quiet,shooter.seated)
			if shooter.kit.remaining>0:
				effects.sound("release",port)
		else:
			effects.discharge(start,start.direction_to(end),cannon)
	var hidden := rifle and shot%5!=1
	if hidden and (surface=="" or not effects.nearby(end,92)):
		return
	if tracers.size()>=96:
		return
	var node: MeshInstance3D
	if tracer_pool.is_empty():
		node = MeshInstance3D.new()
		node.mesh = streak_mesh()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	else:
		node = tracer_pool.pop_back()
		node.show()
	var delta := end-start
	var duration := clampf(delta.length()/(530.0 if cannon else 410.0),.038,.17)
	var item := {"node":node,"time":duration,"life":duration,"from":start,"delta":delta,
		"end":end,"surface":surface if (cannon or rifle) else "","fatal":fatal,"cannon":cannon,
		"fraction":minf(.24,(2.6 if cannon else (.8 if rifle else 1.5))/maxf(.1,delta.length()))}
	node.material_override = streak_paint(2 if cannon else (0 if rifle else 1))
	node.visible = not hidden
	tracers.append(item)
	_draw_streak(item)

func streak_mesh() -> ArrayMesh:
	if shared_streak_mesh==null:
		shared_streak_mesh = ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO,Vector3.FORWARD])
		shared_streak_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
		# A narrow valid culling box for an otherwise zero-area local line.
		shared_streak_mesh.custom_aabb = AABB(Vector3(-.02,-.02,-1.02),Vector3(.04,.04,1.04))
	return shared_streak_mesh

func streak_paint(index: int) -> StandardMaterial3D:
	if shared_streak_paint.is_empty():
		for opacity in [.44,.65,.84]:
			var paint := StandardMaterial3D.new()
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			paint.albedo_color = Color(1.0,.71,.39,opacity)
			shared_streak_paint.append(paint)
	return shared_streak_paint[index]

func _draw_streak(item: Dictionary) -> void:
	if not item.node.visible:
		return
	var span: Vector3 = item.delta*item.fraction
	if span.is_zero_approx():
		item.node.hide()
		return
	var head: float = lerpf(item.fraction,1.,1.-item.time/item.life)
	var start: Vector3 = item.from+item.delta*(head-item.fraction)
	var axis := span.normalized()
	var up := Vector3.RIGHT if absf(axis.y)>.95 else Vector3.UP
	var basis := Basis.looking_at(axis,up)
	basis.z *= span.length()
	item.node.global_transform = Transform3D(basis,start)

func snapshot_field() -> Dictionary:
	var snap := {"step":field_step,"elapsed":time_elapsed,"tickets":objectives.tickets.duplicate(),"cp":objectives.command_points.duplicate(),"points":[],"units":[]}
	for obj in objectives.objectives:
		snap.points.append([obj.owner,obj.progress])
	for u in units:
		var path := []
		var parked: Dictionary = orders.parked_move_for(u) if u.possessed else {}
		var points: Array = u.path if parked.is_empty() else parked.path
		var first: int = u.path_index if parked.is_empty() else 0
		var intent: Vector3 = u.intent if parked.is_empty() else parked.intent
		for i in range(first,points.size()):
			var p: Vector3 = points[i]
			path.append([p.x,p.y,p.z])
		var saved_pos: Vector3 = live_cottage.snapshot_position(u) if live_cottage else u.position
		snap.units.append({"identity":u.identity,"medical":u.medical.duplicate(),"exited":u.exited,"abandoned":u.abandoned,"autonomy":u.autonomy if parked.is_empty() else parked.autonomy,"task":u.task if parked.is_empty() else "Advance","intent":ballistics.pack(intent) if intent.is_finite() else [],"reactive":u.reactive,"shots":u.shots_fired,"pending_motion":u.pending_motion,"carrier":u.carrier,"cargo":u.cargo,"kit":u.kit.snapshot(),"door":u.doorway if u.shelter>=0 else -1,"inside":u.seated,"pos":[saved_pos.x,saved_pos.y,saved_pos.z],"hp":u.hp,
			"cooldown":u.cooldown_left,"suppression":u.suppression,"stance":u.stance,
			"scan":maxf(0,u.scan_wait),"retry":maxf(0,u.retry_motion),"retaliate":u.retaliate_time,"auto_route":tactics.recovery.snapshot(u,time_elapsed),
			"tracked":u.tracked.tactical_id-1 if u.tracked else -1,
			"target":u.target.tactical_id-1 if u.target and not u.possessed else -1,"rng":str(u.rng.state),"attack":u.attack_move,"path":path})
	if orders.formation_mode!=GroupNavigation.Formation.AUTO:
		snap.formation_mode = orders.formation_mode
	snap.combat_version = 1
	snap.terrain_changes = damage.snapshot(self)
	snap.priority = triage.priority
	snap.next_aid = triage.next
	snap.operation = operation.snapshot()
	snap.intel = intel.snapshot()
	snap.corrections = ballistics.corrections.duplicate(true)
	snap.flights = ballistics.pending.duplicate(true)
	snap.bodies = remains.snapshot()
	snap.cohort = tactics.cohort
	snap.route_slice = tactics.route_slice
	snap.objective_claims = tactics.objective_snapshot(time_elapsed)
	snap.next_ai = maxf(0,next_order-time_elapsed)
	snap.district_version = battlefield_generator.district_version
	snap.clear_routes = battlefield_generator.clear_routes
	snap.legacy_layout = battlefield_generator.legacy_layout
	snap.structures = []
	for i in obstacles.size():
		if obstacles[i].has("garrison"):
			var slots = obstacles[i].garrison
			if slots.integrity<100 or not slots.occupants.is_empty():
				snap.structures.append([i,slots.integrity,slots.occupants.keys()])
	return snap

func restore_field(snap: Dictionary) -> void:
	var saved: Variant = snap.get("formation_mode",0)
	var saved_mode := int(saved) if typeof(saved) in [TYPE_INT,TYPE_FLOAT] else 0
	orders.formation_mode = saved_mode if saved_mode>=0 and saved_mode<GroupNavigation.FORMATION_NAMES.size() else GroupNavigation.Formation.AUTO
	hud.sync_formation()
	field_step = int(snap.get("step",0))
	damage.restore(self,snap.get("terrain_changes",{}),false)
	triage.priority = int(snap.get("priority",0))
	triage.next = snap.get("next_aid",0)
	operation.restore(snap.get("operation",{}))
	intel.restore(snap.get("intel",{}))
	ballistics.corrections = snap.get("corrections",[[],[]]).duplicate(true)
	ballistics.pending = snap.get("flights",[]).duplicate(true)
	time_elapsed = snap.elapsed
	tactics.cohort = int(snap.get("cohort",0))
	tactics.route_slice = int(snap.get("route_slice",0))
	next_order = time_elapsed+snap.get("next_ai",0)
	for team in 2:
		objectives.tickets[team] = snap.tickets[team]
		objectives.command_points[team] = snap.cp[team]
	for i in mini(snap.points.size(),objectives.objectives.size()):
		objectives.objectives[i].owner = int(snap.points[i][0])
		objectives.objectives[i].progress = snap.points[i][1]
	for i in units.size():
		var u: TacticalUnit = units[i]
		var row: Dictionary = snap.units[i]
		u.autonomy = int(row.get("autonomy",u.autonomy))
		u.task = row.get("task","Direct")
		u.intent = ballistics.vec(row.intent) if row.get("intent",[]) else Vector3.INF
		u.reactive = row.get("reactive",true)
		u.shots_fired = int(row.get("shots",0))
		u.cargo = int(row.get("cargo",u.cargo))
		if row.has("kit"):
			u.kit.restore(row.kit)
			u.apply_weapon()
			u.set_posture(u.kit.posture)
		if u.kind=="vehicle" and u.presentation:
			u.presentation.rotation.y = u.kit.facing
		u.position = Vector3(row.pos[0],row.pos[1],row.pos[2])
		if row.hp<=0:
			u.take_hit(u.hp,Vector3.ZERO,false,false)
			continue
		u.hp = row.hp
		u.identity = row.get("identity",u.identity)
		u.medical = row.get("medical",u.medical).duplicate()
		if u.medical.state in ["down","stable"]:
			u.show_casualty()
			u.collision_layer = 0
			u.collision_mask = 0
		u.exited = row.get("exited",false)
		u.abandoned = row.get("abandoned",false)
		if u.exited or u.abandoned:
			u.hide()
			u.collision_layer = 0
			u.collision_mask = 0
		u.cooldown_left = row.cooldown
		u.suppression = row.suppression
		u.stance = int(row.stance)
		u.rng.state = int(row.rng)
		var path: Array[Vector3] = []
		for p in row.path:
			path.append(Vector3(p[0],p[1],p[2]))
		u.order_move(path,row.attack)
		if u.kit.vehicle:
			u.velocity = Vector3.FORWARD.rotated(Vector3.UP,u.kit.facing)*u.kit.vehicle.speed
		u.pending_motion = row.get("pending_motion",0)
		u.scan_wait = row.get("scan",0)
		u.retry_motion = row.get("retry",0)
		u.retaliate_time = row.get("retaliate",0)
		if row.get("tracked",-1)>=0:
			u.tracked = units[int(row.tracked)]
		if row.target>=0:
			u.target = units[int(row.target)]

	remains.restore(self,snap.get("bodies",[]))
	for i in units.size():
		var id := int(snap.units[i].get("carrier",0))
		if id>0:
			Carriers.mount(self,units[i],units[id-1])
	for row in snap.get("structures",[]):
		damage_structure(int(row[0]),100-int(row[1]),false)
		for id in row[2]:
			var u: TacticalUnit = units[int(id)]
			var door := int(snap.units[int(id)].get("door",-1))
			if reserve_slot(int(row[0]),int(id),maxi(0,door)) and door>=0:
				u.shelter = int(row[0])
				u.doorway = door
				u.seated = snap.units[int(id)].get("inside",false)
				if u.seated:
					u.collision_layer = 0
					u.collision_mask = 0
	# Restore objective provenance only after restoring obstacle topology.
	# Otherwise loading a damaged map masquerades as a live graph change.
	navigation.clear_derived_route_proofs()
	tactics.restore_objectives(snap.get("objective_claims",[]),units.size(),objectives.objectives.size(),time_elapsed,navigation.revision)
	for i in units.size():
		var u: TacticalUnit = units[i]
		if u.deployed() and not u.possessed and u.shelter<0 and not u.intent.is_finite():
			tactics.recovery.restore(u,snap.units[i].get("auto_route",[]),time_elapsed,navigation)
	intel.refresh_view(self)
