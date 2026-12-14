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

var game_state: GameState = GameState.new()
var simulation_clock: SimulationClock = SimulationClock.new()
var save_system: SaveSystem = SaveSystem.new()
var game_active: bool = false


func start_new_game() -> void:
	game_state = GameState.new()
	game_state.initialize_new_game()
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
