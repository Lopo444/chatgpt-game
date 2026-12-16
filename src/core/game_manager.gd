class_name GameManager
extends Node

const Engagement = preload("res://src/military/engagement.gd")
signal battle_view_changed(visible: bool)
signal battle_report(message: String)
var battle_host
signal contact_started(candidate: Dictionary)
var _contact_keys := {}

signal game_started
signal game_loaded(slot: int)
signal game_saved(slot: int)
signal game_error(message: String)
signal simulation_advanced
signal speed_changed(multiplier: int)
signal pause_changed(paused: bool)
signal settings_changed
signal main_menu_opened
signal country_selected(country_id: String)
signal territorial_change(change: Dictionary)
signal economy_updated(country_id: String)
signal industry_constructed(country_id: String, industry_id: String)

var game_state: GameState = GameState.new()
var world_simulation: WorldSimulation = WorldSimulation.new()
var economy_simulation: EconomySimulation = EconomySimulation.new()
var simulation_clock: SimulationClock = SimulationClock.new()
var save_system: SaveSystem = SaveSystem.new()
var game_active: bool = false
var construction_request_counter: int = 0


func _init() -> void:
	world_simulation.territorial_change.connect(_on_world_territorial_change)
	world_simulation.country_selected.connect(_on_world_country_selected)
	economy_simulation.economy_updated.connect(_on_economy_updated)
	economy_simulation.industry_constructed.connect(_on_industry_constructed)
	economy_simulation.economy_error.connect(_on_economy_error)
	world_simulation.initialize_new_game(game_state, "usa")
	if not economy_simulation.initialize_new_game(
		game_state,
		world_simulation
	):
		game_error.emit("Could not initialize economic state.")


func start_new_game(country_id: String = "") -> void:
	var selected_country_id: String = country_id
	if selected_country_id.is_empty():
		selected_country_id = game_state.get_selected_country_id()
	if selected_country_id.is_empty():
		selected_country_id = world_simulation.get_default_country_id()

	var new_state: GameState = GameState.new()
	if not world_simulation.initialize_new_game(
		new_state,
		selected_country_id
	):
		game_error.emit("Could not initialize a new game.")
		return

	if not economy_simulation.initialize_new_game(
		new_state,
		world_simulation
	):
		game_error.emit("Could not initialize economic state.")
		return

	_close_field()
	game_state = new_state
	simulation_clock.reset()
	game_active = true
	_contact_keys.clear()
	game_started.emit()


func load_game(slot: int) -> bool:
	var result: Dictionary = save_system.load_game(
		slot,
		economy_simulation.get_data_definitions()
	)
	if not result.get("ok", false):
		game_error.emit(String(result.get("error", "Could not load the game.")))
		return false

	var loaded_state: GameState = result["state"] as GameState
	if not economy_simulation.is_valid_runtime_state(loaded_state):
		game_error.emit("Loaded economic state is invalid.")
		return false

	_close_field()
	game_state = loaded_state
	simulation_clock.reset()
	game_active = true
	_contact_keys.clear()
	if not game_state.engagement.is_empty():
		_open_field()
	game_loaded.emit(slot)
	return true


func save_game(slot: int) -> bool:
	if not game_active:
		game_error.emit("A game must be active before it can be saved.")
		return false

	if battle_host != null:
		if battle_host.field.ended:
			finish_engagement()
		else:
			game_state.engagement.snapshot = battle_host.field.snapshot_field()
	var result: Dictionary = save_system.save_game(slot, game_state)
	if not result.get("ok", false):
		game_error.emit(String(result.get("error", "Could not save the game.")))
		return false

	game_saved.emit(slot)
	return true


func get_save_slot_info(slot: int) -> Dictionary:
	return save_system.get_slot_info(
		slot,
		economy_simulation.get_data_definitions()
	)


func get_available_countries() -> Array[Dictionary]:
	return world_simulation.get_available_country_definitions()


func get_world_simulation() -> WorldSimulation:
	return world_simulation


func get_economy_simulation() -> EconomySimulation:
	return economy_simulation


func get_economy_summary(country_id: String = "") -> Dictionary:
	var selected_country_id: String = country_id
	if selected_country_id.is_empty():
		selected_country_id = game_state.get_selected_country_id()
	return economy_simulation.get_economy_summary(
		game_state,
		selected_country_id
	)


func get_available_industry_types() -> Array[Dictionary]:
	return economy_simulation.get_available_industry_types()


func get_economic_good_definition(good_id: String) -> Dictionary:
	return economy_simulation.get_good_definition(good_id)


func construct_industry(
	industry_type_id: String,
	ownership: String = "government",
	region_id: String = ""
) -> bool:
	construction_request_counter += 1
	var request_id: String = "construction_%d_%d" % [
		Time.get_ticks_usec(),
		construction_request_counter,
	]
	return economy_simulation.construct_industry(
		game_state,
		game_state.get_selected_country_id(),
		industry_type_id,
		ownership,
		request_id,
		region_id
	)


func select_country(country_id: String) -> bool:
	return world_simulation.select_country(game_state, country_id)


func get_selected_country_id() -> String:
	return game_state.get_selected_country_id()


func get_selected_country_definition() -> Dictionary:
	return world_simulation.get_country_definition(
		game_state.get_selected_country_id()
	)


func get_territory_owner(territory_id: String) -> String:
	return world_simulation.get_territory_owner(game_state, territory_id)


func get_territory_controller(territory_id: String) -> String:
	return world_simulation.get_territory_controller(game_state, territory_id)


func get_territories_controlled_by(country_id: String) -> Array[String]:
	return world_simulation.get_territories_controlled_by(
		game_state,
		country_id
	)


func change_territory_owner(
	territory_id: String,
	country_id: String
) -> bool:
	return world_simulation.change_political_owner(
		game_state,
		territory_id,
		country_id
	)


func change_territory_controller(
	territory_id: String,
	country_id: String
) -> bool:
	return world_simulation.change_military_controller(
		game_state,
		territory_id,
		country_id
	)


func set_speed_multiplier(multiplier: int) -> bool:
	if not simulation_clock.set_speed_multiplier(multiplier):
		return false
	speed_changed.emit(multiplier)
	pause_changed.emit(simulation_clock.is_paused())
	return true


func set_paused(paused: bool) -> void:
	simulation_clock.set_paused(paused)
	pause_changed.emit(paused)


func toggle_pause() -> void:
	simulation_clock.toggle_pause()
	pause_changed.emit(simulation_clock.is_paused())


func is_paused() -> bool:
	return simulation_clock.is_paused()


func get_speed_multiplier() -> int:
	return simulation_clock.get_speed_multiplier()


func get_simulation_datetime() -> Dictionary:
	return game_state.get_simulation_datetime()


func get_simulation_unix_time() -> int:
	return game_state.get_simulation_unix_time()


func get_game_state() -> GameState:
	return game_state


func get_simulation_clock() -> SimulationClock:
	return simulation_clock


func is_game_active() -> bool:
	return game_active


func return_to_main_menu() -> void:
	_close_field()
	game_active = false
	simulation_clock.set_paused(true)
	main_menu_opened.emit()


func set_setting(key: String, value: Variant) -> void:
	game_state.set_setting(key, value)
	settings_changed.emit()


func get_setting(key: String, default_value: Variant = null) -> Variant:
	return game_state.get_setting(key, default_value)


func exit_game() -> void:
	get_tree().quit()


func _process(delta: float) -> void:
	if not game_active:
		return

	var step_count: int = simulation_clock.advance(delta)
	if step_count == 0:
		return

	var seconds_per_step: int = simulation_clock.get_fixed_step_seconds()
	var elapsed_seconds: int = step_count * seconds_per_step
	game_state.advance_simulation(elapsed_seconds)
	if not economy_simulation.advance(game_state, elapsed_seconds):
		game_error.emit("Economic simulation update failed.")
	var active := {}
	for candidate in contacts():
		var key := "|".join(candidate.participants)
		active[key] = true
		if not _contact_keys.has(key):
			contact_started.emit(candidate)
	_contact_keys = active
	simulation_advanced.emit()


func _on_world_territorial_change(change: Dictionary) -> void:
	# A changed controller can revoke access before arrival.
	for id in game_state.formations:
		var group: Dictionary = game_state.formations[id]
		for step in group.route:
			if group.departure+step[2]<=game_state.simulation_unix_time:
				continue
			var value := routes.sample(routes.cell(Vector2(step[0],step[1])))
			if not routes.allowed(value,group.owner,game_state.territorial_control):
				_halt(id,false)
				break
	territorial_change.emit(change)


func _on_world_country_selected(country_id: String) -> void:
	country_selected.emit(country_id)


func _on_economy_updated(country_id: String) -> void:
	economy_updated.emit(country_id)


func _on_industry_constructed(
	country_id: String,
	industry_id: String
) -> void:
	industry_constructed.emit(country_id, industry_id)


func _on_economy_error(message: String) -> void:
	game_error.emit(message)

var routes := preload("res://src/world/land_routes.gd").new()

func cancel_movement(id: String) -> bool:
	return _halt(id,true)

func _halt(id: String, player: bool) -> bool:
	var g: Dictionary = game_state.formations.get(id,{})
	if not game_active or g.is_empty() or (player and g.owner!=game_state.selected_country_id) or g.target.is_empty():
		return false
	var point := formation_location(id)
	if point.get("adm0")!=g.owner:
		return false
	point.road = bool(routes.sample(routes.cell(GameState.Forces.xy(point))) & routes.ROAD)
	GameState.Forces.settle(g,point,game_state.simulation_unix_time)
	return true

func order_formation(id: String, point: Vector2) -> bool:
	if not game_active or not game_state.formations.has(id):
		return false
	var group: Dictionary = game_state.formations[id]
	if id in game_state.engagement.get("participants",[]) or group.personnel<=0:
		return false
	if group.owner != game_state.selected_country_id:
		return false
	var area := world_simulation.subdivision_at(point)
	if area.is_empty() or area.adm0 != group.owner:
		return false
	var control: Dictionary = game_state.territorial_control.get(area.territory_id, {})
	if control.get("controller_country_id", group.owner) != group.owner:
		return false
	return game_state.Forces.order(group, area, game_state.simulation_unix_time,routes,game_state.territorial_control)

# Query the current location, never the order destination. Transit across
# unmapped water returns no land engagement site.
func formation_location(id: String) -> Dictionary:
	var group: Dictionary = game_state.formations.get(id,{})
	if group.is_empty() or group.origin.is_empty():
		return {}
	var point := GameState.Forces.position(group, game_state.simulation_unix_time)
	return world_simulation.subdivision_at(point)

# Proximity candidates only. Diplomacy determines hostility in a later layer.
func contacts() -> Array:
	var result := []
	var active := []
	for id in game_state.formations:
		var g: Dictionary = game_state.formations[id]
		if g.origin.is_empty():
			continue
		var p := GameState.Forces.position(g,game_state.simulation_unix_time)
		for other in active:
			if g.owner!=other.owner and GeographicProjection.distance_km(p,other.point)<=12.0:
				result.append({"participants":[other.id,id],"location":world_simulation.subdivision_at(p)})
		active.append({"id":id,"owner":g.owner,"point":p})
	return result

func _open_field() -> void:
	battle_host = preload("res://src/tactical/campaign_field.gd").new()
	add_child(battle_host)
	battle_host.open(self,game_state.engagement)
	game_state.engagement.snapshot = battle_host.field.snapshot_field()

func _close_field() -> void:
	if battle_host != null:
		battle_host.hide()
		battle_host.process_mode = Node.PROCESS_MODE_DISABLED
		battle_host.queue_free()
		battle_host = null
		battle_view_changed.emit(false)

func intercept(id: String) -> bool:
	if not game_active or battle_host != null or not game_state.engagement.is_empty():
		return false
	var group: Dictionary = game_state.formations.get(id,{})
	if group.is_empty() or group.owner!=game_state.selected_country_id or group.personnel<=0:
		return false
	# Prefer an actual contact when the player explicitly chooses to engage.
	for candidate in contacts():
		if id not in candidate.participants:
			continue
		var other_id: String = candidate.participants[1] if candidate.participants[0]==id else candidate.participants[0]
		var enemy: Dictionary = game_state.formations[other_id]
		var site := formation_location(id)
		var other_site := formation_location(other_id)
		if site.get("adm0")!=group.owner or other_site.get("adm0")!=enemy.owner or enemy.personnel<=0:
			continue
		if not group.target.is_empty():
			_halt(id,false)
		if not enemy.target.is_empty():
			_halt(other_id,false)
		Engagement.begin(game_state,[id,other_id],group.origin)
		_open_field()
		battle_host.focus_battle(true)
		return true
	if group.target.is_empty():
		return false
	if game_state.simulation_unix_time<=group.departure or Engagement.roster(group).is_empty():
		return false
	for other in game_state.formations:
		var opponent: Dictionary = game_state.formations[other]
		if opponent.owner==group.owner or not opponent.origin.is_empty() or Engagement.roster(opponent).is_empty():
			continue
		if not _halt(id,true):
			return false
		Engagement.begin(game_state,[id,other],group.origin)
		_open_field()
		battle_host.focus_battle(true)
		return true
	return false

func finish_engagement() -> void:
	if battle_host==null or not battle_host.field.ended:
		return
	var result := Engagement.resolve(game_state,battle_host.field.winner_team,battle_host.field.units)
	_close_field()
	if result.is_empty():
		return
	var winner := int(result.winner)
	var site: Dictionary = result.site
	var outcome := "Draw"
	if winner>=0:
		var country: String = game_state.formations[result.participants[winner]].owner
		outcome = country.to_upper()+" victory"
		if game_state.territorial_control.has(site.territory_id):
			world_simulation.change_military_controller(game_state,site.territory_id,country)
	battle_report.emit("%s | %s | Personnel lost %d / %d" % [site.name,outcome,result.losses[0].personnel,result.losses[1].personnel])
