class_name GameState
extends RefCounted

const START_DATE: Dictionary = {
	"year": 2025,
	"month": 1,
	"day": 1,
	"hour": 0,
	"minute": 0,
	"second": 0,
}

var simulation_unix_time: int = 0
var selected_country_id: String = ""
var countries: Dictionary[String, Dictionary] = {}
var player_controlled_country_ids: Array[String] = []
var economic_state: Dictionary[String, Dictionary] = {}
var military_formation_refs: Array[String] = []
var territorial_control: Dictionary[String, Dictionary] = {}
var active_battle_refs: Array[String] = []
var settings: Dictionary = {}


func initialize_new_game(
	country_definitions: Dictionary,
	territory_definitions: Dictionary,
	selected_country: String,
	regional_definitions: Dictionary = {}
) -> bool:
	var country_data: Variant = country_definitions.get("countries")
	var territory_data: Variant = territory_definitions.get("territories")
	var regional_data: Variant = regional_definitions.get("regions")
	if country_data is not Dictionary or territory_data is not Dictionary:
		push_error("Cannot initialize game with invalid world definitions.")
		return false
	if not regional_definitions.is_empty() and regional_data is not Dictionary:
		push_error("Cannot initialize game with invalid regional definitions.")
		return false
	if not country_data.has(selected_country):
		push_error("Cannot initialize game with an unknown selected country.")
		return false

	var new_simulation_unix_time: int = Time.get_unix_time_from_datetime_dict(
		START_DATE
	)
	var new_selected_country_id: String = selected_country
	var new_countries: Dictionary[String, Dictionary] = {}
	var new_economic_state: Dictionary[String, Dictionary] = {}
	for country_id in country_data.keys():
		var country: Dictionary = country_data[country_id]
		new_countries[String(country_id)] = {
			"id": country["id"],
			"name": country["name"],
		}
		new_economic_state[String(country_id)] = {
			"population": country["starting_population"],
			"treasury": country["starting_treasury"],
		}

	var new_player_controlled_country_ids: Array[String] = [selected_country]
	var new_military_formation_refs: Array[String] = ["formation_usa_1"]
	var new_territorial_control: Dictionary[String, Dictionary] = {}
	for territory_id in territory_data.keys():
		var territory: Dictionary = territory_data[territory_id]
		new_territorial_control[String(territory_id)] = {
			"owner_country_id": territory["political_owner_country_id"],
			"controller_country_id": territory["military_controller_country_id"],
		}
	if regional_data is Dictionary:
		for region_id in regional_data.keys():
			if new_territorial_control.has(region_id):
				push_error("Regional territory ID conflicts with a territory ID.")
				return false
			var region: Dictionary = regional_data[region_id]
			new_territorial_control[String(region_id)] = {
				"owner_country_id": region["political_owner_country_id"],
				"controller_country_id": region["military_controller_country_id"],
			}
	var new_active_battle_refs: Array[String] = []
	var new_settings: Dictionary = {
		"pause_on_error": false,
	}

	simulation_unix_time = new_simulation_unix_time
	selected_country_id = new_selected_country_id
	countries = new_countries
	player_controlled_country_ids = new_player_controlled_country_ids
	economic_state = new_economic_state
	military_formation_refs = new_military_formation_refs
	territorial_control = new_territorial_control
	active_battle_refs = new_active_battle_refs
	settings = new_settings
	return true


func advance_simulation(seconds: int) -> void:
	if seconds < 0:
		push_error("Simulation time cannot advance by a negative value.")
		return
	simulation_unix_time += seconds


func get_simulation_datetime() -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(simulation_unix_time)


func get_simulation_unix_time() -> int:
	return simulation_unix_time


func get_country_ids() -> Array[String]:
	var country_ids: Array[String] = []
	for country_id in countries.keys():
		country_ids.append(String(country_id))
	return country_ids


func get_country(country_id: String) -> Dictionary:
	return countries.get(country_id, {})


func get_selected_country_id() -> String:
	return selected_country_id


func set_selected_country_id(country_id: String) -> bool:
	if not countries.has(country_id):
		return false
	selected_country_id = country_id
	player_controlled_country_ids = [country_id]
	return true


func get_economic_state(country_id: String) -> Dictionary:
	return economic_state.get(country_id, {})


func get_territory_owner(territory_id: String) -> String:
	var territory: Dictionary = territorial_control.get(territory_id, {})
	return String(territory.get("owner_country_id", ""))


func get_territory_controller(territory_id: String) -> String:
	var territory: Dictionary = territorial_control.get(territory_id, {})
	return String(territory.get("controller_country_id", ""))


func set_territory_owner(territory_id: String, country_id: String) -> bool:
	if not territorial_control.has(territory_id) or not countries.has(country_id):
		return false
	territorial_control[territory_id]["owner_country_id"] = country_id
	return true


func set_territory_controller(territory_id: String, country_id: String) -> bool:
	if not territorial_control.has(territory_id) or not countries.has(country_id):
		return false
	territorial_control[territory_id]["controller_country_id"] = country_id
	return true


func get_territories_controlled_by(country_id: String) -> Array[String]:
	var result: Array[String] = []
	for territory_id in territorial_control.keys():
		if get_territory_controller(String(territory_id)) == country_id:
			result.append(String(territory_id))
	return result


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value


func get_setting(key: String, default_value: Variant = null) -> Variant:
	return settings.get(key, default_value)


func to_dictionary() -> Dictionary:
	return {
		"simulation_unix_time": simulation_unix_time,
		"selected_country_id": selected_country_id,
		"countries": countries.duplicate(true),
		"player_controlled_country_ids": player_controlled_country_ids.duplicate(),
		"economic_state": economic_state.duplicate(true),
		"military_formation_refs": military_formation_refs.duplicate(),
		"territorial_control": territorial_control.duplicate(true),
		"active_battle_refs": active_battle_refs.duplicate(),
		"settings": settings.duplicate(true),
	}


func from_dictionary(data: Dictionary, format_version: int = 2) -> bool:
	if not is_valid_state_dictionary(data, format_version):
		return false

	countries = _parse_countries(data["countries"])
	player_controlled_country_ids = _parse_string_array(data["player_controlled_country_ids"])
	economic_state = _parse_dictionary(data["economic_state"])
	military_formation_refs = _parse_string_array(data["military_formation_refs"])
	territorial_control = _parse_dictionary(data["territorial_control"])
	active_battle_refs = _parse_string_array(data["active_battle_refs"])
	settings = data["settings"].duplicate(true)
	simulation_unix_time = int(data["simulation_unix_time"])
	if format_version == 1:
		selected_country_id = player_controlled_country_ids[0]
	else:
		selected_country_id = data["selected_country_id"]
	return true


static func is_valid_state_dictionary(
	data: Dictionary,
	format_version: int = 2
) -> bool:
	var required_keys: Array[String] = [
		"simulation_unix_time",
		"countries",
		"player_controlled_country_ids",
		"economic_state",
		"military_formation_refs",
		"territorial_control",
		"active_battle_refs",
		"settings",
	]
	if format_version == 2:
		required_keys.append("selected_country_id")
	if format_version != 1 and format_version != 2:
		return false
	for key in required_keys:
		if not data.has(key):
			return false

	if not _is_nonnegative_integer(data["simulation_unix_time"]):
		return false
	if not _is_countries_dictionary(data["countries"]):
		return false
	if not _is_country_id_array(
		data["player_controlled_country_ids"],
		data["countries"]
	):
		return false
	if format_version == 1 and data["player_controlled_country_ids"].is_empty():
		return false
	if not _is_economic_state_map(data["economic_state"], data["countries"]):
		return false
	if not _is_reference_array(data["military_formation_refs"], "formation_"):
		return false
	if not _is_territorial_control_map(
		data["territorial_control"],
		data["countries"]
	):
		return false
	if not _is_reference_array(data["active_battle_refs"], "battle_"):
		return false
	if not _is_settings_dictionary(data["settings"]):
		return false
	if format_version == 2:
		if not _is_country_identifier(data["selected_country_id"]):
			return false
		if not data["countries"].has(data["selected_country_id"]):
			return false
		if not data["player_controlled_country_ids"].has(
			data["selected_country_id"]
		):
			return false

	return true


static func _is_nonnegative_integer(value: Variant) -> bool:
	if value is int:
		return value >= 0
	if value is float:
		return value >= 0.0 and is_equal_approx(value, floor(value))
	return false


static func _is_nonempty_string(value: Variant) -> bool:
	if value is StringName:
		value = String(value)
	return value is String and not value.is_empty()


static func _is_country_identifier(value: Variant) -> bool:
	if value is StringName:
		value = String(value)
	if value is not String:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[a-z]{3}$")
	return regex.search(value) != null


static func _is_countries_dictionary(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	for country_id in value.keys():
		if not _is_country_identifier(country_id):
			return false
		var country_data: Variant = value[country_id]
		if country_data is not Dictionary:
			return false
		if not country_data.has("id") or not country_data.has("name"):
			return false
		if not _is_country_identifier(country_data["id"]):
			return false
		if String(country_data["id"]) != String(country_id):
			return false
		if not _is_nonempty_string(country_data["name"]):
			return false
	return true


static func _is_country_id_array(value: Variant, countries: Dictionary) -> bool:
	if value is not Array:
		return false
	var seen: Dictionary = {}
	for item in value:
		if not _is_country_identifier(item) or not countries.has(item):
			return false
		if seen.has(item):
			return false
		seen[item] = true
	return true


static func _is_economic_state_map(
	value: Variant,
	countries: Dictionary
) -> bool:
	if value is not Dictionary:
		return false
	for country_id in countries.keys():
		if not value.has(country_id):
			return false
	for key in value.keys():
		if not _is_country_identifier(key) or not countries.has(key):
			return false
		var economic_record: Variant = value[key]
		if economic_record is not Dictionary:
			return false
		if not economic_record.has("population") or not economic_record.has("treasury"):
			return false
		if not _is_nonnegative_integer(economic_record["population"]):
			return false
		if not _is_nonnegative_integer(economic_record["treasury"]):
			return false
	return true


static func _is_territorial_control_map(
	value: Variant,
	countries: Dictionary
) -> bool:
	if value is not Dictionary:
		return false
	for territory_id in value.keys():
		if not _is_nonempty_string(territory_id):
			return false
		var territory_record: Variant = value[territory_id]
		if territory_record is not Dictionary:
			return false
		if not territory_record.has("owner_country_id"):
			return false
		if not territory_record.has("controller_country_id"):
			return false
		var owner_id: Variant = territory_record["owner_country_id"]
		var controller_id: Variant = territory_record["controller_country_id"]
		if not _is_country_identifier(owner_id) or not countries.has(owner_id):
			return false
		if not _is_country_identifier(controller_id) or not countries.has(controller_id):
			return false
	return true


static func _is_reference_array(value: Variant, prefix: String) -> bool:
	if value is not Array:
		return false
	var seen: Dictionary = {}
	var regex: RegEx = RegEx.new()
	regex.compile("^" + prefix + "[a-z][a-z0-9_]*$")
	for item in value:
		if item is not String or regex.search(item) == null:
			return false
		if seen.has(item):
			return false
		seen[item] = true
	return true


static func _is_settings_dictionary(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	if not value.has("pause_on_error"):
		return false
	for key in value.keys():
		if key is not String and key is not StringName:
			return false
		if key != "pause_on_error":
			return false
	if value["pause_on_error"] is not bool:
		return false
	return true


static func _parse_string_array(value: Array) -> Array[String]:
	var result: Array[String] = []
	for item in value:
		result.append(String(item))
	return result


static func _parse_countries(value: Dictionary) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for country_id in value.keys():
		result[String(country_id)] = value[country_id].duplicate(true)
	return result


static func _parse_dictionary(value: Dictionary) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for key in value.keys():
		result[String(key)] = value[key].duplicate(true)
	return result
