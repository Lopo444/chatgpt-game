extends SceneTree

var territorial_events: Array[Dictionary] = []


func _init() -> void:
	var failures: Array[String] = []
	var world_simulation: WorldSimulation = WorldSimulation.new("res://data")
	var state: GameState = GameState.new()

	world_simulation.territorial_change.connect(_on_territorial_change)

	_test_country_initialization(world_simulation, state, failures)
	_test_territory_initialization(world_simulation, state, failures)
	_test_world_data_consistency(world_simulation, failures)
	_test_territorial_commands(world_simulation, state, failures)
	_test_country_selection(world_simulation, state, failures)
	_test_save_load(world_simulation, state, failures)

	if failures.is_empty():
		print("World simulation tests passed.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _test_country_initialization(
	world_simulation: WorldSimulation,
	state: GameState,
	failures: Array[String]
) -> void:
	if not world_simulation.is_ready():
		failures.append("World definitions did not load.")
	if not world_simulation.initialize_new_game(state, "usa"):
		failures.append("World simulation did not initialize a new game.")
	if state.get_country_ids().size() != 3:
		failures.append("Country initialization did not create three countries.")
	if state.get_selected_country_id() != "usa":
		failures.append("Country initialization did not select the USA.")
	var usa: Dictionary = world_simulation.get_country_definition("usa")
	if usa.get("capital") != "Washington, D.C.":
		failures.append("Country definition did not load its capital.")
	if usa.get("statistics_status") != "provisional":
		failures.append("Country definition did not mark provisional statistics.")


func _test_territory_initialization(
	world_simulation: WorldSimulation,
	state: GameState,
	failures: Array[String]
) -> void:
	if state.territorial_control.size() != 12:
		failures.append("Territory initialization did not create 12 records.")
	if not state.territorial_control.has("usa_northeast"):
		failures.append("Coarse territory initialization was missing.")
	if not state.territorial_control.has("region_usa_california"):
		failures.append("Regional territory initialization was missing.")
	if state.get_territory_owner("usa_northeast") != "usa":
		failures.append("Territory owner initialization was incorrect.")
	if state.get_territory_controller("usa_northeast") != "usa":
		failures.append("Territory controller initialization was incorrect.")
	var territory: Dictionary = world_simulation.get_territory_definition(
		"fra_north"
	)
	if territory.get("terrain") != "Mountains":
		failures.append("Territory terrain definition was incorrect.")


func _test_world_data_consistency(
	world_simulation: WorldSimulation,
	failures: Array[String]
) -> void:
	var country_definitions: Dictionary = world_simulation.world_data.get_country_definitions()
	var territory_definitions: Dictionary = world_simulation.world_data.get_territory_definitions()
	if not WorldData._is_valid_country_territory_references(
		country_definitions["countries"],
		territory_definitions["territories"]
	):
		failures.append("Country territory references are inconsistent.")

	var malformed_neighbors: Dictionary = territory_definitions.duplicate(true)
	malformed_neighbors["territories"]["usa_northeast"]["neighbors"].clear()
	if WorldData._is_valid_territory_data(
		malformed_neighbors,
		country_definitions["countries"]
	):
		failures.append("Non-reciprocal territory neighbors were accepted.")


func _test_territorial_commands(
	world_simulation: WorldSimulation,
	state: GameState,
	failures: Array[String]
) -> void:
	if not world_simulation.change_political_owner(
		state,
		"usa_northeast",
		"fra"
	):
		failures.append("Valid political ownership change failed.")
	if state.get_territory_owner("usa_northeast") != "fra":
		failures.append("Political ownership query did not return the new owner.")

	if not world_simulation.change_military_controller(
		state,
		"usa_northeast",
		"gbr"
	):
		failures.append("Valid military control change failed.")
	if state.get_territory_controller("usa_northeast") != "gbr":
		failures.append("Military control query did not return the new controller.")

	if world_simulation.change_political_owner(state, "usa_northeast", "zzz"):
		failures.append("Invalid country identifier was accepted.")
	if world_simulation.change_military_controller(
		state,
		"missing_territory",
		"gbr"
	):
		failures.append("Invalid territory identifier was accepted.")

	var controlled: Array[String] = world_simulation.get_territories_controlled_by(
		state,
		"gbr"
	)
	if not controlled.has("usa_northeast"):
		failures.append("Controlled-territory query missed a territory.")
	if territorial_events.is_empty():
		failures.append("Territorial-change event was not emitted.")
	else:
		var event: Dictionary = territorial_events[-1]
		if event.get("territory_id") != "usa_northeast":
			failures.append("Territorial-change event had the wrong territory.")
		if event.get("change_type") != "military_controller":
			failures.append("Territorial-change event had the wrong change type.")
		if event.get("previous_value") != "usa":
			failures.append("Territorial-change event had the wrong previous value.")
		if event.get("new_value") != "gbr":
			failures.append("Territorial-change event had the wrong new value.")


func _test_country_selection(
	world_simulation: WorldSimulation,
	state: GameState,
	failures: Array[String]
) -> void:
	if not world_simulation.select_country(state, "fra"):
		failures.append("Valid country selection failed.")
	if state.get_selected_country_id() != "fra":
		failures.append("Country selection did not update authoritative state.")
	if world_simulation.select_country(state, "zzz"):
		failures.append("Invalid country selection was accepted.")


func _test_save_load(
	world_simulation: WorldSimulation,
	state: GameState,
	failures: Array[String]
) -> void:
	var economy_simulation: EconomySimulation = EconomySimulation.new(
		"res://data"
	)
	if not economy_simulation.initialize_new_game(state, world_simulation):
		failures.append("World save test could not initialize economy state.")
		return

	var save_system: SaveSystem = SaveSystem.new(
		"user://world_simulation_test_saves"
	)
	save_system.create_save_directory()
	save_system.delete_save(1)
	save_system.delete_save(2)

	if not save_system.save_game(1, state):
		failures.append("World state could not be saved.")
	else:
		var load_result: Dictionary = save_system.load_game(1)
		if not load_result.get("ok", false):
			failures.append("World state could not be loaded.")
		else:
			var loaded_state: GameState = load_result["state"] as GameState
			if loaded_state.get_selected_country_id() != "fra":
				failures.append("Save/load did not preserve selected country.")
			if loaded_state.get_territory_owner("usa_northeast") != "fra":
				failures.append("Save/load did not preserve political owner.")
			if loaded_state.get_territory_controller("usa_northeast") != "gbr":
				failures.append("Save/load did not preserve military controller.")

	var version_one_data: Dictionary = state.to_dictionary()
	version_one_data.erase("selected_country_id")
	var version_one_save: Dictionary = {
		"format_version": 1,
		"saved_at": "2025-01-01",
		"game_state": version_one_data,
	}
	_write_text(
		save_system.get_save_path(2),
		JSON.stringify(version_one_save)
	)
	var version_one_result: Dictionary = save_system.load_game(2)
	if not version_one_result.get("ok", false):
		failures.append("Version-one save could not be loaded.")
	else:
		var version_one_state: GameState = version_one_result["state"] as GameState
		if version_one_state.get_selected_country_id() != "fra":
			failures.append("Version-one compatibility did not restore selection.")

	var incomplete_version_one_data: Dictionary = state.to_dictionary()
	incomplete_version_one_data.erase("selected_country_id")
	incomplete_version_one_data["player_controlled_country_ids"] = []
	var incomplete_version_one_save: Dictionary = {
		"format_version": 1,
		"saved_at": "2025-01-01",
		"game_state": incomplete_version_one_data,
	}
	_write_text(
		save_system.get_save_path(2),
		JSON.stringify(incomplete_version_one_save)
	)
	var incomplete_version_one_result: Dictionary = save_system.load_game(2)
	if incomplete_version_one_result.get("ok", false):
		failures.append("Incomplete version-one save was accepted.")

	save_system.delete_save(1)
	save_system.delete_save(2)


func _on_territorial_change(change: Dictionary) -> void:
	territorial_events.append(change)


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Test could not write: " + path)
		return
	file.store_string(text)
	file.close()
