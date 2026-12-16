extends SceneTree


func _init() -> void:
	var failures: Array[String] = []

	_test_state(failures)
	_test_state_validation(failures)
	_test_clock(failures)
	_test_save_system(failures)
	_test_game_manager(failures)

	if failures.is_empty():
		print("Core framework tests passed.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _test_state(failures: Array[String]) -> void:
	var state: GameState = _create_initialized_state(failures)
	if state.get_country_ids().size() != 3:
		failures.append("New game did not initialize countries.")
	if not state.get_country_ids().has("usa"):
		failures.append("New game did not initialize country identifiers.")
	if not state.player_controlled_country_ids.has("usa"):
		failures.append("New game did not initialize player-controlled countries.")
	if state.get_economic_state("usa").is_empty():
		failures.append("New game did not initialize economic state.")
	if state.military_formation_refs.is_empty():
		failures.append("New game did not initialize formation references.")
	if state.territorial_control.is_empty():
		failures.append("New game did not initialize territorial control.")

	var initial_time: int = state.get_simulation_unix_time()
	state.advance_simulation(3600)
	if state.get_simulation_unix_time() != initial_time + 3600:
		failures.append("State did not advance simulation time.")


func _test_clock(failures: Array[String]) -> void:
	var clock: SimulationClock = SimulationClock.new()
	for speed in SimulationClock.SPEED_MULTIPLIERS:
		clock.reset()
		clock.set_speed_multiplier(speed)
		var minutes := 0
		for frame in 600:
			minutes += clock.advance(1.0/60.0)
		print("Playback ",speed,"x / 10 s = ",minutes," minutes")
		if minutes != speed*10:
			failures.append("Playback drift")
	if clock.advance(10.0)!=64 or clock.advance(0.01)!=16:
		failures.append("Lost catch-up minutes")
	clock.reset()
	clock.set_paused(false)
	clock.set_speed_multiplier(1)
	if clock.advance(59.0 / 60.0) != 0:
		failures.append("Clock advanced before a fixed step.")
	if clock.advance(1.0 / 60.0) != 1:
		failures.append("Clock did not produce one fixed step.")

	clock.reset()
	clock.set_speed_multiplier(2)
	if clock.advance(30.0 / 60.0) != 1:
		failures.append("2x clock did not apply its speed multiplier.")

	clock.reset()
	clock.set_speed_multiplier(8)
	if clock.advance(1.0) != 8:
		failures.append("8x clock did not produce eight fixed steps.")

	clock.set_paused(true)
	if clock.advance(1.0) != 0:
		failures.append("Paused clock advanced.")

	clock.set_paused(false)
	if clock.get_speed_multiplier() not in SimulationClock.SPEED_MULTIPLIERS:
		failures.append("Unpausing did not preserve a valid speed.")
	if clock.is_paused():
		failures.append("Clock did not unpause.")

	clock.set_paused(true)
	clock.toggle_pause()
	if clock.is_paused():
		failures.append("Repeated pause/toggle did not unpause.")
	clock.toggle_pause()
	if not clock.is_paused():
		failures.append("Repeated pause/toggle did not pause.")

	clock.speed_multiplier = 0
	clock.set_paused(false)
	if clock.get_speed_multiplier() != 1:
		failures.append("Unpausing did not replace an invalid speed.")

	if clock.set_speed_multiplier(0):
		failures.append("Clock accepted invalid speed 0.")
	if clock.set_speed_multiplier(3):
		failures.append("Clock accepted invalid speed 3.")
	if clock.set_speed_multiplier(-1):
		failures.append("Clock accepted invalid negative speed.")


func _test_state_validation(failures: Array[String]) -> void:
	var state: GameState = _create_initialized_state(failures)
	var valid_data: Dictionary = state.to_dictionary()

	var missing_country_name: Dictionary = valid_data.duplicate(true)
	missing_country_name["countries"]["usa"].erase("name")
	if GameState.is_valid_state_dictionary(missing_country_name):
		failures.append("State accepted a country without a name.")

	var mismatched_country_id: Dictionary = valid_data.duplicate(true)
	mismatched_country_id["countries"]["usa"]["id"] = "gbr"
	if GameState.is_valid_state_dictionary(mismatched_country_id):
		failures.append("State accepted a mismatched country identifier.")

	var incomplete_economy: Dictionary = valid_data.duplicate(true)
	incomplete_economy["economic_state"]["usa"].erase("treasury")
	if GameState.is_valid_state_dictionary(incomplete_economy):
		failures.append("State accepted an incomplete economic record.")

	var unknown_territory_owner: Dictionary = valid_data.duplicate(true)
	unknown_territory_owner["territorial_control"]["usa_northeast"]["owner_country_id"] = "zzz"
	if GameState.is_valid_state_dictionary(unknown_territory_owner):
		failures.append("State accepted an unknown territory owner.")

	var invalid_time: Dictionary = valid_data.duplicate(true)
	invalid_time["simulation_unix_time"] = -1
	if GameState.is_valid_state_dictionary(invalid_time):
		failures.append("State accepted a negative simulation time.")

	var invalid_settings: Dictionary = valid_data.duplicate(true)
	invalid_settings["settings"]["pause_on_error"] = "false"
	if GameState.is_valid_state_dictionary(invalid_settings):
		failures.append("State accepted an invalid setting value.")

	var invalid_formation: Dictionary = valid_data.duplicate(true)
	invalid_formation["military_formation_refs"] = ["invalid"]
	if GameState.is_valid_state_dictionary(invalid_formation):
		failures.append("State accepted an invalid formation reference.")

	var invalid_battle: Dictionary = valid_data.duplicate(true)
	invalid_battle["active_battle_refs"] = ["invalid"]
	if GameState.is_valid_state_dictionary(invalid_battle):
		failures.append("State accepted an invalid battle reference.")

	var original_time: int = state.get_simulation_unix_time()
	if state.from_dictionary(invalid_time):
		failures.append("State accepted malformed data.")
	if state.get_simulation_unix_time() != original_time:
		failures.append("Invalid state data corrupted the active state.")


func _test_save_system(failures: Array[String]) -> void:
	var save_system: SaveSystem = SaveSystem.new("user://core_framework_test_saves")
	if not save_system.create_save_directory():
		failures.append("Save system could not create its directory.")
		return

	for slot in range(1, 4):
		save_system.delete_save(slot)

	var state: GameState = _create_initialized_state(failures)
	state.advance_simulation(3600)

	var save_result: Dictionary = save_system.save_game(1, state)
	if not save_result.get("ok", false):
		failures.append("Save system could not save a valid state.")
	else:
		var load_result: Dictionary = save_system.load_game(1)
		if not load_result.get("ok", false):
			failures.append("Save system could not load a valid state.")
		else:
			var loaded_state: GameState = load_result["state"] as GameState
			if loaded_state.get_simulation_unix_time() != state.get_simulation_unix_time():
				failures.append("Loaded state did not restore simulation time.")

	state.advance_simulation(3600)
	var updated_save_result: Dictionary = save_system.save_game(1, state)
	if not updated_save_result.get("ok", false):
		failures.append("Save system could not overwrite an existing save.")
	else:
		var updated_load_result: Dictionary = save_system.load_game(1)
		if not updated_load_result.get("ok", false):
			failures.append("Save system could not load an overwritten save.")
		else:
			var updated_state: GameState = updated_load_result["state"] as GameState
			if updated_state.get_simulation_unix_time() != state.get_simulation_unix_time():
				failures.append("Overwritten save did not preserve the updated state.")

	_write_text(save_system.get_save_path(2), "{invalid json")
	var corrupted_result: Dictionary = save_system.load_game(2)
	if corrupted_result.get("ok", false):
		failures.append("Corrupted save was accepted.")

	var invalid_state_data: Dictionary = state.to_dictionary()
	invalid_state_data["economic_state"] = {"usa": "invalid"}
	var invalid_save_data: Dictionary = {
		"format_version": SaveSystem.CURRENT_FORMAT_VERSION,
		"saved_at": "2025-01-01",
		"game_state": invalid_state_data,
	}
	_write_text(save_system.get_save_path(2), JSON.stringify(invalid_save_data))
	var invalid_state_result: Dictionary = save_system.load_game(2)
	if invalid_state_result.get("ok", false):
		failures.append("Save with invalid state structure was accepted.")

	var incompatible_data: Dictionary = {
		"format_version": SaveSystem.CURRENT_FORMAT_VERSION + 1,
		"saved_at": "2025-01-01",
		"game_state": state.to_dictionary(),
	}
	_write_text(save_system.get_save_path(3), JSON.stringify(incompatible_data))
	var incompatible_result: Dictionary = save_system.load_game(3)
	if incompatible_result.get("ok", false):
		failures.append("Incompatible save was accepted.")

	for slot in range(1, 4):
		save_system.delete_save(slot)


func _test_game_manager(failures: Array[String]) -> void:
	var manager: GameManager = GameManager.new()
	manager.start_new_game()
	if not manager.is_game_active():
		failures.append("Game manager did not activate a new game.")
	if manager.get_game_state().get_country_ids().is_empty():
		failures.append("Game manager did not initialize authoritative state.")
	if manager.get_simulation_clock() == null:
		failures.append("Game manager did not expose its simulation clock.")

	manager.set_speed_multiplier(1)
	var initial_time: int = manager.get_simulation_unix_time()
	manager._process(1.0)
	if manager.get_simulation_unix_time() != initial_time + 60:
		failures.append("Game manager did not advance strategic time.")

	manager.set_paused(true)
	var paused_time: int = manager.get_simulation_unix_time()
	manager._process(1.0)
	if manager.get_simulation_unix_time() != paused_time:
		failures.append("Game manager did not respect pause.")

	manager.set_speed_multiplier(1)
	manager._process(1.0)
	var active_time: int = manager.get_simulation_unix_time()
	manager.return_to_main_menu()
	if manager.is_game_active():
		failures.append("Main-menu lifecycle did not deactivate the game.")
	if not manager.is_paused():
		failures.append("Main-menu lifecycle did not pause the clock.")
	manager._process(1.0)
	if manager.get_simulation_unix_time() != active_time:
		failures.append("Simulation advanced after returning to the main menu.")

	manager.start_new_game()
	var fresh_time: int = manager.get_simulation_unix_time()
	var expected_fresh_time: int = Time.get_unix_time_from_datetime_dict(
		GameState.START_DATE
	)
	if fresh_time != expected_fresh_time:
		failures.append("New game did not initialize fresh state.")

	manager.save_system = SaveSystem.new("user://core_manager_test_saves")
	manager.save_system.create_save_directory()
	manager.save_system.delete_save(1)
	manager.start_new_game()
	manager.set_speed_multiplier(1)
	manager._process(1.0)
	var saved_time: int = manager.get_simulation_unix_time()
	if not manager.save_game(1):
		failures.append("Game manager could not save lifecycle test state.")
	manager.start_new_game()
	manager.get_game_state().advance_simulation(3600)
	if not manager.load_game(1):
		failures.append("Game manager could not load lifecycle test state.")
	if manager.get_simulation_unix_time() != saved_time:
		failures.append("Game manager did not restore loaded lifecycle state.")
	manager.save_system.delete_save(1)
	manager.free()


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Test could not write: " + path)
		return
	file.store_string(text)
	file.close()


func _create_initialized_state(failures: Array[String]) -> GameState:
	var state: GameState = GameState.new()
	var world_simulation: WorldSimulation = WorldSimulation.new("res://data")
	if not world_simulation.initialize_new_game(state, "usa"):
		failures.append("Core test could not initialize world definitions.")
	var economy_simulation: EconomySimulation = EconomySimulation.new(
		"res://data"
	)
	if not economy_simulation.initialize_new_game(
		state,
		world_simulation
	):
		failures.append("Core test could not initialize economy definitions.")
	return state
