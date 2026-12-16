class_name WorldSimulation
extends RefCounted

signal territorial_change(change: Dictionary)
signal country_selected(country_id: String)

var world_data: WorldData = WorldData.new()
var ready: bool = false


func _init(data_directory: String = "res://data") -> void:
	ready = world_data.load_definitions(data_directory)


func initialize_new_game(state: GameState, selected_country_id: String) -> bool:
	if not ready:
		push_error("World definitions are not ready.")
		return false
	if not is_valid_country_id(selected_country_id):
		push_error("Cannot initialize a game with an invalid country.")
		return false

	if not state.initialize_new_game(
		world_data.get_country_definitions(),
		world_data.get_territory_definitions(),
		selected_country_id,
		world_data.get_regional_territory_definitions()
	):
		return false
	return true


func select_country(state: GameState, country_id: String) -> bool:
	if not is_valid_country_id(country_id):
		push_error("Invalid country selection: " + country_id)
		return false
	if not state.set_selected_country_id(country_id):
		push_error("Could not select country: " + country_id)
		return false
	country_selected.emit(country_id)
	return true


func change_political_owner(
	state: GameState,
	territory_id: String,
	country_id: String
) -> bool:
	if not _is_valid_change(state, territory_id, country_id):
		return false
	var previous_value: String = state.get_territory_owner(territory_id)
	if previous_value == country_id:
		return false
	if not state.set_territory_owner(territory_id, country_id):
		return false
	territorial_change.emit({
		"territory_id": territory_id,
		"previous_value": previous_value,
		"new_value": country_id,
		"change_type": "political_owner",
	})
	return true


func change_military_controller(
	state: GameState,
	territory_id: String,
	country_id: String
) -> bool:
	if not _is_valid_change(state, territory_id, country_id):
		return false
	var previous_value: String = state.get_territory_controller(territory_id)
	if previous_value == country_id:
		return false
	if not state.set_territory_controller(territory_id, country_id):
		return false
	territorial_change.emit({
		"territory_id": territory_id,
		"previous_value": previous_value,
		"new_value": country_id,
		"change_type": "military_controller",
	})
	return true


func get_available_country_definitions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not ready:
		return result
	var countries: Dictionary = world_data.get_country_definitions()["countries"]
	for country_id in countries.keys():
		result.append(countries[country_id].duplicate(true))
	return result


func get_country_ids() -> Array[String]:
	var result: Array[String] = []
	if not ready:
		return result
	for country_id in world_data.get_country_definitions()["countries"].keys():
		result.append(String(country_id))
	return result


func get_country_definition(country_id: String) -> Dictionary:
	if not ready or not is_valid_country_id(country_id):
		return {}
	return world_data.get_country_definitions()["countries"].get(
		country_id,
		{}
	).duplicate(true)


func get_territory_ids() -> Array[String]:
	var result: Array[String] = []
	if not ready:
		return result
	for territory_id in world_data.get_territory_definitions()["territories"].keys():
		result.append(String(territory_id))
	return result


func get_territory_definition(territory_id: String) -> Dictionary:
	if not ready or not is_valid_territory_id(territory_id):
		return {}
	return world_data.get_territory_definitions()["territories"].get(
		territory_id,
		{}
	).duplicate(true)


func get_regional_territory_ids() -> Array[String]:
	var result: Array[String] = []
	if not ready:
		return result
	var regions: Dictionary = world_data.get_regional_territory_definitions()[
		"regions"
	]
	for region_id in regions.keys():
		result.append(String(region_id))
	return result


func get_regional_territory_ids_by_country(
	country_id: String
) -> Array[String]:
	var result: Array[String] = []
	if not is_valid_country_id(country_id):
		return result
	for region_id in get_regional_territory_ids():
		var region: Dictionary = get_regional_territory_definition(region_id)
		if region["country_id"] == country_id:
			result.append(region_id)
	return result


func get_regional_territory_definition(region_id: String) -> Dictionary:
	if not ready or not is_valid_regional_territory_id(region_id):
		return {}
	return world_data.get_regional_territory_definitions()["regions"].get(
		region_id,
		{}
	).duplicate(true)


func get_regional_territory_geometry(region_id: String) -> Dictionary:
	var region: Dictionary = get_regional_territory_definition(region_id)
	if region.is_empty():
		return {}
	return region["geometry"].duplicate(true)


func get_regional_territory_owner(
	state: GameState,
	region_id: String
) -> String:
	if not is_valid_regional_territory_id(region_id):
		return ""
	return state.get_territory_owner(region_id)


func get_regional_territory_controller(
	state: GameState,
	region_id: String
) -> String:
	if not is_valid_regional_territory_id(region_id):
		return ""
	return state.get_territory_controller(region_id)


func get_geographic_region_ids() -> Array[String]:
	var result: Array[String] = []
	if not ready:
		return result
	var regions: Dictionary = world_data.get_geographic_region_definitions()[
		"regions"
	]
	for region_id in regions.keys():
		result.append(String(region_id))
	return result


func get_geographic_region_definition(region_id: String) -> Dictionary:
	if not ready or not is_valid_geographic_region_id(region_id):
		return {}
	return world_data.get_geographic_region_definitions()["regions"].get(
		region_id,
		{}
	).duplicate(true)


func get_geographic_region_geometry(region_id: String) -> Dictionary:
	var region: Dictionary = get_geographic_region_definition(region_id)
	if region.is_empty():
		return {}
	return region["geometry"].duplicate(true)


func get_region_owner(state: GameState, region_id: String) -> String:
	var territory_refs: Array[String] = get_region_territory_refs(region_id)
	if territory_refs.is_empty():
		return ""
	var owner_id: String = state.get_territory_owner(territory_refs[0])
	if owner_id.is_empty():
		return ""
	for territory_id in territory_refs:
		if state.get_territory_owner(territory_id) != owner_id:
			return ""
	return owner_id


func get_region_controller(state: GameState, region_id: String) -> String:
	var territory_refs: Array[String] = get_region_territory_refs(region_id)
	if territory_refs.is_empty():
		return ""
	var controller_id: String = state.get_territory_controller(
		territory_refs[0]
	)
	if controller_id.is_empty():
		return ""
	for territory_id in territory_refs:
		if state.get_territory_controller(territory_id) != controller_id:
			return ""
	return controller_id


func get_region_territory_refs(region_id: String) -> Array[String]:
	var region: Dictionary = get_geographic_region_definition(region_id)
	if region.is_empty():
		return []
	var result: Array[String] = []
	for territory_id in region["territory_refs"]:
		result.append(String(territory_id))
	return result


func get_territory_owner(state: GameState, territory_id: String) -> String:
	if not is_valid_world_territory_id(territory_id):
		return ""
	return state.get_territory_owner(territory_id)


func get_territory_controller(state: GameState, territory_id: String) -> String:
	if not is_valid_world_territory_id(territory_id):
		return ""
	return state.get_territory_controller(territory_id)


func get_territories_controlled_by(
	state: GameState,
	country_id: String
) -> Array[String]:
	if not is_valid_country_id(country_id):
		return []
	return state.get_territories_controlled_by(country_id)


func get_default_country_id() -> String:
	if not ready:
		return ""
	var country_ids: Array[String] = get_country_ids()
	if country_ids.has("usa"):
		return "usa"
	if country_ids.is_empty():
		return ""
	return country_ids[0]


func is_valid_country_id(country_id: String) -> bool:
	if not ready:
		return false
	return world_data.get_country_definitions()["countries"].has(country_id)


func is_valid_territory_id(territory_id: String) -> bool:
	if not ready:
		return false
	return world_data.get_territory_definitions()["territories"].has(territory_id)


func is_valid_regional_territory_id(region_id: String) -> bool:
	if not ready:
		return false
	return world_data.get_regional_territory_definitions()["regions"].has(
		region_id
	)


func is_valid_world_territory_id(territory_id: String) -> bool:
	return is_valid_territory_id(territory_id) or is_valid_regional_territory_id(
		territory_id
	)


func is_valid_geographic_region_id(region_id: String) -> bool:
	if not ready:
		return false
	return world_data.get_geographic_region_definitions()["regions"].has(
		region_id
	)


func is_ready() -> bool:
	return ready


func _is_valid_change(
	state: GameState,
	territory_id: String,
	country_id: String
) -> bool:
	if not is_valid_world_territory_id(territory_id):
		push_error("Invalid territory identifier: " + territory_id)
		return false
	if not is_valid_country_id(country_id):
		push_error("Invalid country identifier: " + country_id)
		return false
	if state == null:
		push_error("Cannot change territory state without a game state.")
		return false
	return true

var _admin = null

func subdivision_at(point: Vector2) -> Dictionary:
	if _admin == null:
		_admin = preload("res://src/world/admin_index.gd").new()
	return _admin.lookup(point)

func visible_subdivisions(bounds: Rect2) -> Array:
	if _admin == null:
		_admin = preload("res://src/world/admin_index.gd").new()
	return _admin.visible(bounds)
