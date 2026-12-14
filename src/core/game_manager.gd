class_name GameManager
extends Node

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

var game_state: GameState = GameState.new()
var world_simulation: WorldSimulation = WorldSimulation.new()
var simulation_clock: SimulationClock = SimulationClock.new()
var save_system: SaveSystem = SaveSystem.new()
var game_active: bool = false


func _init() -> void:
	world_simulation.territorial_change.connect(_on_world_territorial_change)
	world_simulation.country_selected.connect(_on_world_country_selected)
	world_simulation.initialize_new_game(game_state, "usa")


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

	game_state = new_state
	simulation_clock.reset()
	game_active = true
	game_started.emit()


func load_game(slot: int) -> bool:
	var result: Dictionary = save_system.load_game(slot)
	if not result.get("ok", false):
		game_error.emit(String(result.get("error", "Could not load the game.")))
		return false

	game_state = result["state"] as GameState
	simulation_clock.reset()
	game_active = true
	game_loaded.emit(slot)
	return true


func save_game(slot: int) -> bool:
	if not game_active:
		game_error.emit("A game must be active before it can be saved.")
		return false

	var result: Dictionary = save_system.save_game(slot, game_state)
	if not result.get("ok", false):
		game_error.emit(String(result.get("error", "Could not save the game.")))
		return false

	game_saved.emit(slot)
	return true


func get_save_slot_info(slot: int) -> Dictionary:
	return save_system.get_slot_info(slot)


func get_available_countries() -> Array[Dictionary]:
	return world_simulation.get_available_country_definitions()


func get_world_simulation() -> WorldSimulation:
	return world_simulation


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
	game_state.advance_simulation(step_count * seconds_per_step)
	simulation_advanced.emit()


func _on_world_territorial_change(change: Dictionary) -> void:
	territorial_change.emit(change)


func _on_world_country_selected(country_id: String) -> void:
	country_selected.emit(country_id)
