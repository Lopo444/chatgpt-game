extends SceneTree

var territorial_events: Array[Dictionary] = []


func _init() -> void:
	var failures: Array[String] = []

	_test_regional_data(failures)
	_test_regional_validation(failures)
	_test_regional_integration(failures)
	_test_regional_save_load(failures)
	_test_regional_selection(failures)
	_test_regional_benchmark(failures)

	if failures.is_empty():
		print("Regional geography tests passed.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _test_regional_data(failures: Array[String]) -> void:
	var world_data: WorldData = WorldData.new()
	if not world_data.load_definitions("res://data"):
		failures.append("Regional definitions did not load.")
		return

	var regional_data: Dictionary = world_data.get_regional_territory_definitions()
	var source: Dictionary = regional_data["source"]
	if source["license"] != "Public Domain":
		failures.append("Regional source license was not documented.")
	if source["resolution"] != "1:10m":
		failures.append("Regional source resolution was incorrect.")

	var regions: Dictionary = regional_data["regions"]
	if regions.size() != 6:
		failures.append("Expected six regional territories.")
	var expected_ids: Array[String] = [
		"region_usa_california",
		"region_usa_nevada",
		"region_gbr_north_yorkshire",
		"region_gbr_east_riding_of_yorkshire",
		"region_fra_paris",
		"region_fra_hauts_de_seine",
	]
	for region_id in expected_ids:
		if not regions.has(region_id):
			failures.append("Missing stable regional territory ID: " + region_id)

	var countries: Dictionary = world_data.get_country_definitions()["countries"]
	for country_id in countries.keys():
		var region_refs: Array = countries[country_id]["regional_territory_refs"]
		if region_refs.size() != 2:
			failures.append("Country did not reference two regional territories.")
		for region_id in region_refs:
			if not regions.has(region_id):
				failures.append("Country referenced an unknown regional territory.")
			elif regions[region_id]["country_id"] != country_id:
				failures.append("Country-region relationship was inconsistent.")


func _test_regional_validation(failures: Array[String]) -> void:
	var world_data: WorldData = WorldData.new()
	if not world_data.load_definitions("res://data"):
		failures.append("Regional validation data did not load.")
		return

	var countries: Dictionary = world_data.get_country_definitions()["countries"]
	var raw_data: Dictionary = WorldData._load_json(
		"res://data/regional_territories.json"
	)
	if not WorldData._is_valid_regional_data(raw_data, countries):
		failures.append("Valid regional data was rejected.")

	var duplicate_id: Dictionary = raw_data.duplicate(true)
	duplicate_id["regions"].append(duplicate_id["regions"][0].duplicate(true))
	if WorldData._is_valid_regional_data(duplicate_id, countries):
		failures.append("Duplicate regional territory ID was accepted.")

	var missing_country: Dictionary = raw_data.duplicate(true)
	missing_country["regions"][0]["country_id"] = "zzz"
	if WorldData._is_valid_regional_data(missing_country, countries):
		failures.append("Missing country reference was accepted.")

	var invalid_coordinate: Dictionary = raw_data.duplicate(true)
	invalid_coordinate["regions"][0]["center"]["longitude"] = 181.0
	if WorldData._is_valid_regional_data(invalid_coordinate, countries):
		failures.append("Invalid geographic coordinate was accepted.")

	var malformed_geometry: Dictionary = raw_data.duplicate(true)
	malformed_geometry["regions"][0]["geometry"] = {
		"type": "Polygon",
		"coordinates": [
			[
				[0, 0],
				[1, 0],
				[1, 1],
				[0, 1],
			],
		],
	}
	if WorldData._is_valid_regional_data(malformed_geometry, countries):
		failures.append("Malformed polygon was accepted.")

	var invalid_neighbor: Dictionary = raw_data.duplicate(true)
	invalid_neighbor["regions"][0]["neighbors"] = ["missing_region"]
	if WorldData._is_valid_regional_data(invalid_neighbor, countries):
		failures.append("Invalid neighbor reference was accepted.")

	var duplicate_neighbor: Dictionary = raw_data.duplicate(true)
	duplicate_neighbor["regions"][0]["neighbors"] = [
		"region_usa_nevada",
		"region_usa_nevada",
	]
	if WorldData._is_valid_regional_data(duplicate_neighbor, countries):
		failures.append("Duplicate neighbor was accepted.")

	var self_neighbor: Dictionary = raw_data.duplicate(true)
	self_neighbor["regions"][0]["neighbors"] = ["region_usa_california"]
	if WorldData._is_valid_regional_data(self_neighbor, countries):
		failures.append("Self-referencing neighbor was accepted.")

	var nonreciprocal_neighbor: Dictionary = raw_data.duplicate(true)
	nonreciprocal_neighbor["regions"][0]["neighbors"] = []
	if WorldData._is_valid_regional_data(nonreciprocal_neighbor, countries):
		failures.append("Non-reciprocal neighbor was accepted.")

	var nonadjacent_neighbor: Dictionary = raw_data.duplicate(true)
	nonadjacent_neighbor["regions"][0]["neighbors"] = [
		"region_gbr_north_yorkshire",
	]
	nonadjacent_neighbor["regions"][2]["neighbors"] = [
		"region_usa_california",
	]
	if WorldData._is_valid_regional_data(nonadjacent_neighbor, countries):
		failures.append("Non-adjacent neighbor was accepted.")

	var invalid_owner: Dictionary = raw_data.duplicate(true)
	invalid_owner["regions"][0]["political_owner_country_id"] = "zzz"
	if WorldData._is_valid_regional_data(invalid_owner, countries):
		failures.append("Invalid ownership reference was accepted.")

	var invalid_controller: Dictionary = raw_data.duplicate(true)
	invalid_controller["regions"][0]["military_controller_country_id"] = "zzz"
	if WorldData._is_valid_regional_data(invalid_controller, countries):
		failures.append("Invalid military-control reference was accepted.")

	var inconsistent_relationship: Dictionary = raw_data.duplicate(true)
	var inconsistent_countries: Dictionary = countries.duplicate(true)
	inconsistent_countries["usa"]["regional_territory_refs"] = [
		"region_gbr_north_yorkshire",
		"region_usa_nevada",
	]
	if WorldData._is_valid_regional_data(
		inconsistent_relationship,
		inconsistent_countries
	):
		failures.append("Inconsistent country-region relationship was accepted.")


func _test_regional_integration(failures: Array[String]) -> void:
	var world_simulation: WorldSimulation = WorldSimulation.new("res://data")
	var state: GameState = GameState.new()
	world_simulation.territorial_change.connect(_on_territorial_change)

	if not world_simulation.initialize_new_game(state, "usa"):
		failures.append("Regional world state did not initialize.")
	if state.territorial_control.size() != 12:
		failures.append("Regional territories were not added to authoritative state.")
	if state.get_territory_owner("region_usa_california") != "usa":
		failures.append("Regional owner initialization was incorrect.")
	if state.get_territory_controller("region_usa_california") != "usa":
		failures.append("Regional controller initialization was incorrect.")

	var usa_regions: Array[String] = world_simulation.get_regional_territory_ids_by_country(
		"usa"
	)
	if usa_regions.size() != 2:
		failures.append("Country-to-region lookup failed.")

	if not world_simulation.change_political_owner(
		state,
		"region_usa_california",
		"gbr"
	):
		failures.append("Regional political ownership change failed.")
	if not world_simulation.change_military_controller(
		state,
		"region_usa_california",
		"fra"
	):
		failures.append("Regional military control change failed.")
	if state.get_territory_owner("region_usa_california") != "gbr":
		failures.append("Regional owner query failed.")
	if state.get_territory_controller("region_usa_california") != "fra":
		failures.append("Regional controller query failed.")
	if world_simulation.get_territory_owner(
		state,
		"region_usa_california"
	) != "gbr":
		failures.append("General territory owner query rejected a region.")

	var controlled: Array[String] = world_simulation.get_territories_controlled_by(
		state,
		"fra"
	)
	if not controlled.has("region_usa_california"):
		failures.append("Regional control lookup failed.")

	if territorial_events.is_empty():
		failures.append("Regional territorial-change event was not emitted.")
	else:
		var event: Dictionary = territorial_events[-1]
		if event.get("territory_id") != "region_usa_california":
			failures.append("Regional event had the wrong territory.")
		if event.get("change_type") != "military_controller":
			failures.append("Regional event had the wrong change type.")
		if event.get("previous_value") != "usa":
			failures.append("Regional event had the wrong previous value.")
		if event.get("new_value") != "fra":
			failures.append("Regional event had the wrong new value.")

	var event_count: int = territorial_events.size()
	var manager: GameManager = GameManager.new()
	manager.territorial_change.connect(_on_territorial_change)
	if not manager.change_territory_controller(
		"region_usa_california",
		"gbr"
	):
		failures.append("Manager did not forward a regional control change.")
	if territorial_events.size() != event_count + 1:
		failures.append("Manager did not forward territorial-change events.")
	manager.free()


func _test_regional_save_load(failures: Array[String]) -> void:
	var world_simulation: WorldSimulation = WorldSimulation.new("res://data")
	var state: GameState = GameState.new()
	world_simulation.initialize_new_game(state, "usa")
	var economy_simulation: EconomySimulation = EconomySimulation.new(
		"res://data"
	)
	if not economy_simulation.initialize_new_game(state, world_simulation):
		failures.append("Regional save test could not initialize economy state.")
		return
	world_simulation.select_country(state, "fra")
	world_simulation.change_political_owner(
		state,
		"region_usa_california",
		"gbr"
	)
	world_simulation.change_military_controller(
		state,
		"region_usa_california",
		"fra"
	)

	var save_system: SaveSystem = SaveSystem.new(
		"user://regional_geography_test_saves"
	)
	save_system.create_save_directory()
	save_system.delete_save(1)
	save_system.delete_save(2)

	if not save_system.save_game(1, state):
		failures.append("Regional state could not be saved.")
	else:
		var load_result: Dictionary = save_system.load_game(1)
		if not load_result.get("ok", false):
			failures.append("Regional state could not be loaded.")
		else:
			var loaded_state: GameState = load_result["state"] as GameState
			if loaded_state.get_selected_country_id() != "fra":
				failures.append("Regional save did not preserve selected country.")
			if loaded_state.get_territory_owner(
				"region_usa_california"
			) != "gbr":
				failures.append("Regional save did not preserve owner.")
			if loaded_state.get_territory_controller(
				"region_usa_california"
			) != "fra":
				failures.append("Regional save did not preserve controller.")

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
		failures.append("Version-one save with regional state could not load.")
	else:
		var version_one_state: GameState = version_one_result["state"] as GameState
		if version_one_state.get_selected_country_id() != "fra":
			failures.append("Version-one selected country was not restored.")
		if version_one_state.get_territory_owner(
			"region_usa_california"
		) != "gbr":
			failures.append("Version-one regional owner was not restored.")

	var active_snapshot: Dictionary = state.to_dictionary()
	var conflict_regional_data: Dictionary = world_simulation.world_data.get_regional_territory_definitions().duplicate(
		true
	)
	conflict_regional_data["regions"]["usa_northeast"] = (
		conflict_regional_data["regions"]["region_usa_california"].duplicate(true)
	)
	conflict_regional_data["regions"]["usa_northeast"]["id"] = "usa_northeast"
	if state.initialize_new_game(
		world_simulation.world_data.get_country_definitions(),
		world_simulation.world_data.get_territory_definitions(),
		"usa",
		conflict_regional_data
	):
		failures.append("Conflicting regional data was accepted.")
	if state.to_dictionary() != active_snapshot:
		failures.append("Invalid regional data partially replaced active state.")

	var manager: GameManager = GameManager.new()
	manager.save_system = SaveSystem.new(
		"user://regional_manager_test_saves"
	)
	manager.save_system.create_save_directory()
	manager.save_system.delete_save(1)
	manager.start_new_game("usa")
	_write_text(manager.save_system.get_save_path(1), "{invalid json")
	if manager.load_game(1):
		failures.append("Invalid save replaced active game state.")
	if manager.get_game_state().get_territory_owner(
		"region_usa_california"
	) != "usa":
		failures.append("Invalid save partially replaced active game state.")
	manager.save_system.delete_save(1)
	manager.free()

	save_system.delete_save(1)
	save_system.delete_save(2)


func _test_regional_selection(failures: Array[String]) -> void:
	var world_simulation: WorldSimulation = WorldSimulation.new("res://data")
	var region: Dictionary = world_simulation.get_regional_territory_definition(
		"region_usa_california"
	)
	var center: Dictionary = region["center"]
	var point: Vector2 = GeographicProjection.project(
		float(center["longitude"]),
		float(center["latitude"])
	)
	var parsed: Dictionary = GeographicGeometry.parse_geometry(region["geometry"])
	var selected: String = GeographicGeometry.find_region_at_point(
		point,
		{"region_usa_california": parsed}
	)
	if selected != "region_usa_california":
		failures.append("Regional territory selection calculation failed.")

	var map_position: Vector2 = Vector2(-119.0, 37.0)
	var screen_position: Vector2 = StrategicMapView.map_to_screen(
		map_position,
		Vector2(-117.0, 38.0),
		10.0,
		Vector2(100, 100)
	)
	if StrategicMapView.screen_to_map(
		screen_position,
		Vector2(-117.0, 38.0),
		10.0,
		Vector2(100, 100)
	) != map_position:
		failures.append("Regional map coordinate transform failed.")

	var state: GameState = GameState.new()
	world_simulation.initialize_new_game(state, "usa")
	var map_view: StrategicMapView = StrategicMapView.new()
	map_view.set_size(Vector2(100, 100))
	map_view.configure(world_simulation, state)
	map_view.set_map_mode(StrategicMapView.MapMode.SUBDIVISION)
	map_view.camera_offset = Vector2(-117.0, 38.0)
	map_view.zoom = 10.0
	var selection_screen_position: Vector2 = StrategicMapView.map_to_screen(
		point,
		map_view.camera_offset,
		map_view.zoom,
		map_view.get_size()
	)
	map_view._select_subdivision(selection_screen_position)
	if map_view.selected_subdivision_id != "region_usa_california":
		failures.append("Regional selection failed after zoom and pan.")
	map_view.free()


func _test_regional_benchmark(failures: Array[String]) -> void:
	var start_time: int = Time.get_ticks_usec()
	var world_data: WorldData = WorldData.new()
	if not world_data.load_definitions("res://data"):
		failures.append("Regional benchmark could not load data.")
		return
	var load_time_usec: int = Time.get_ticks_usec() - start_time

	start_time = Time.get_ticks_usec()
	var parsed_regions: Dictionary = {}
	var regions: Dictionary = world_data.get_regional_territory_definitions()[
		"regions"
	]
	for region_id in regions.keys():
		parsed_regions[region_id] = GeographicGeometry.parse_geometry(
			regions[region_id]["geometry"]
		)
	var preparation_time_usec: int = Time.get_ticks_usec() - start_time

	start_time = Time.get_ticks_usec()
	for index in range(10000):
		if not WorldData._is_region_id("region_usa_california"):
			failures.append("Regional lookup benchmark failed.")
	var lookup_time_usec: int = Time.get_ticks_usec() - start_time

	start_time = Time.get_ticks_usec()
	var point: Vector2 = Vector2(-119.2641315, 37.2656045)
	for index in range(1000):
		GeographicGeometry.find_region_at_point(point, parsed_regions)
	var selection_time_usec: int = Time.get_ticks_usec() - start_time

	print(
		"Regional load time: %d us; preparation time: %d us; lookup time: %d us; selection time: %d us" % [
			load_time_usec,
			preparation_time_usec,
			lookup_time_usec,
			selection_time_usec,
		]
	)


func _on_territorial_change(change: Dictionary) -> void:
	territorial_events.append(change)


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Test could not write: " + path)
		return
	file.store_string(text)
	file.close()
