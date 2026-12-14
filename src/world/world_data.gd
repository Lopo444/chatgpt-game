class_name WorldData
extends RefCounted

const TERRAIN_TYPES: Array[String] = [
	"Urban",
	"Plains",
	"Forest",
	"Mountains",
	"Desert",
	"Coastal",
]

var country_definitions: Dictionary = {}
var territory_definitions: Dictionary = {}


func load_definitions(data_directory: String) -> bool:
	var country_data: Dictionary = _load_json(
		data_directory.path_join("countries.json")
	)
	if country_data.is_empty() or not _is_valid_country_data(country_data):
		push_error("Could not load valid country definitions.")
		return false

	var territory_data: Dictionary = _load_json(
		data_directory.path_join("territories.json")
	)
	if territory_data.is_empty() or not _is_valid_territory_data(
		territory_data,
		country_data["countries"]
	):
		push_error("Could not load valid territory definitions.")
		return false
	if not _is_valid_country_territory_references(
		country_data["countries"],
		territory_data["territories"]
	):
		push_error("Country territory references are invalid.")
		return false

	country_definitions = country_data
	territory_definitions = territory_data
	return true


func get_country_definitions() -> Dictionary:
	return country_definitions


func get_territory_definitions() -> Dictionary:
	return territory_definitions


static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("World data file does not exist: " + path)
		return {}

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Could not open world data file: " + path)
		return {}
	var json_text: String = file.get_as_text()
	file.close()

	var parsed_data: Variant = JSON.parse_string(json_text)
	if parsed_data is not Dictionary:
		push_error("World data file contains invalid JSON: " + path)
		return {}
	return parsed_data


static func _is_valid_country_data(data: Dictionary) -> bool:
	var countries: Variant = data.get("countries")
	if countries is not Dictionary or countries.is_empty():
		return false

	for country_id in countries.keys():
		if not _is_country_id(country_id):
			return false
		var country: Variant = countries[country_id]
		if country is not Dictionary:
			return false
		if country.get("id") != country_id:
			return false
		if not _is_nonempty_string(country.get("name")):
			return false
		if not _is_nonempty_string(country.get("color")):
			return false
		if not _is_html_color(country.get("color")):
			return false
		if not _is_nonempty_string(country.get("capital")):
			return false
		if not _is_nonnegative_integer(country.get("starting_population")):
			return false
		if not _is_nonnegative_integer(country.get("starting_treasury")):
			return false
		if country.get("statistics_status") != "provisional":
			return false
		if not _is_string_array(country.get("controlled_territory_refs")):
			return false
	return true


static func _is_valid_territory_data(
	data: Dictionary,
	countries: Dictionary
) -> bool:
	var territories: Variant = data.get("territories")
	if territories is not Dictionary or territories.is_empty():
		return false

	for territory_id in territories.keys():
		if not _is_nonempty_string(territory_id):
			return false
		var territory: Variant = territories[territory_id]
		if territory is not Dictionary:
			return false
		if territory.get("id") != territory_id:
			return false
		if not _is_nonempty_string(territory.get("name")):
			return false
		if territory.get("terrain") not in TERRAIN_TYPES:
			return false
		if not _is_country_id(territory.get("political_owner_country_id")):
			return false
		if not countries.has(territory.get("political_owner_country_id")):
			return false
		if not _is_country_id(territory.get("military_controller_country_id")):
			return false
		if not countries.has(territory.get("military_controller_country_id")):
			return false
		if not _is_string_array(territory.get("neighbors")):
			return false
		for neighbor_id in territory["neighbors"]:
			if neighbor_id == territory_id or not territories.has(neighbor_id):
				return false
		if not _is_map_position(territory.get("map_position")):
			return false

	for territory_id in territories.keys():
		var territory: Dictionary = territories[territory_id]
		for neighbor_id in territory["neighbors"]:
			var neighbor: Dictionary = territories[neighbor_id]
			if not neighbor["neighbors"].has(territory_id):
				return false
	return true


static func _is_valid_country_territory_references(
	countries: Dictionary,
	territories: Dictionary
) -> bool:
	var referenced_territories: Dictionary = {}
	for country_id in countries.keys():
		var country: Dictionary = countries[country_id]
		var territory_refs: Array = country["controlled_territory_refs"]
		for territory_id in territory_refs:
			if not territories.has(territory_id):
				return false
			if referenced_territories.has(territory_id):
				return false
			var territory: Dictionary = territories[territory_id]
			if territory["political_owner_country_id"] != country_id:
				return false
			referenced_territories[territory_id] = true
	return referenced_territories.size() == territories.size()


static func _is_country_id(value: Variant) -> bool:
	if value is not String:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[a-z]{3}$")
	return regex.search(value) != null


static func _is_nonempty_string(value: Variant) -> bool:
	return value is String and not value.is_empty()


static func _is_html_color(value: Variant) -> bool:
	if value is not String:
		return false
	if value.length() != 7 and value.length() != 9:
		return false
	if not value.begins_with("#"):
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^#[0-9A-Fa-f]+$")
	return regex.search(value) != null


static func _is_nonnegative_integer(value: Variant) -> bool:
	if value is int:
		return value >= 0
	if value is float:
		return value >= 0.0 and is_equal_approx(value, floor(value))
	return false


static func _is_string_array(value: Variant) -> bool:
	if value is not Array:
		return false
	for item in value:
		if item is not String:
			return false
	return true


static func _is_map_position(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	return _is_nonnegative_integer(value.get("x")) and _is_nonnegative_integer(
		value.get("y")
	)
