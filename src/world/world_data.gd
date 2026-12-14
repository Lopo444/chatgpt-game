class_name WorldData
extends RefCounted

const TERRAIN_TYPES: Array[String] = [
	"Urban",
	"Plains",
	"Forest",
	"Mountains",
	"Desert",
	"Coastal",
	"Mixed",
	"Unknown",
]

var country_definitions: Dictionary = {}
var territory_definitions: Dictionary = {}
var geographic_region_definitions: Dictionary = {}
var regional_territory_definitions: Dictionary = {}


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

	var geographic_data: Dictionary = _load_json(
		data_directory.path_join("geographic_regions.json")
	)
	if geographic_data.is_empty() or not _is_valid_geographic_data(
		geographic_data,
		country_data["countries"],
		territory_data["territories"]
	):
		push_error("Could not load valid geographic region definitions.")
		return false

	var regional_data: Dictionary = _load_json(
		data_directory.path_join("regional_territories.json")
	)
	if regional_data.is_empty() or not _is_valid_regional_data(
		regional_data,
		country_data["countries"]
	):
		push_error("Could not load valid regional territory definitions.")
		return false

	country_definitions = country_data
	territory_definitions = territory_data
	geographic_region_definitions = geographic_data
	regional_territory_definitions = {
		"source": regional_data["source"].duplicate(true),
		"regions": _normalize_regional_regions(regional_data["regions"]),
	}
	return true


func get_country_definitions() -> Dictionary:
	return country_definitions


func get_territory_definitions() -> Dictionary:
	return territory_definitions


func get_geographic_region_definitions() -> Dictionary:
	return geographic_region_definitions


func get_regional_territory_definitions() -> Dictionary:
	return regional_territory_definitions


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
		if not _is_string_array(country.get("geographic_region_refs")):
			return false
		if country["geographic_region_refs"].is_empty():
			return false
		if not _is_string_array(country.get("regional_territory_refs")):
			return false
		if country["regional_territory_refs"].is_empty():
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


static func _is_valid_geographic_data(
	data: Dictionary,
	countries: Dictionary,
	territories: Dictionary
) -> bool:
	if data.get("schema_version") != 1:
		return false
	if not _is_valid_source(data.get("source")):
		return false
	var regions: Variant = data.get("regions")
	if regions is not Dictionary or regions.is_empty():
		return false

	for region_id in regions.keys():
		if not _is_nonempty_string(region_id):
			return false
		var region: Variant = regions[region_id]
		if region is not Dictionary:
			return false
		if region.get("id") != region_id:
			return false
		if not _is_nonempty_string(region.get("display_name")):
			return false
		var country_id: Variant = region.get("country_id")
		if not _is_country_id(country_id) or not countries.has(country_id):
			return false
		if region.get("terrain") not in TERRAIN_TYPES:
			return false
		if not _is_string_array(region.get("territory_refs")):
			return false
		if region["territory_refs"].is_empty():
			return false
		var seen_territory_refs: Dictionary = {}
		for territory_id in region["territory_refs"]:
			if not territories.has(territory_id):
				return false
			if seen_territory_refs.has(territory_id):
				return false
			seen_territory_refs[territory_id] = true
			var territory: Dictionary = territories[territory_id]
			if territory["political_owner_country_id"] != country_id:
				return false
		if not _is_string_array(region.get("neighbors")):
			return false
		for neighbor_id in region["neighbors"]:
			if neighbor_id == region_id or not regions.has(neighbor_id):
				return false
		if not _is_geographic_center(region.get("center")):
			return false
		if not GeographicGeometry.is_valid_geometry(region.get("geometry")):
			return false

	for region_id in regions.keys():
		var region: Dictionary = regions[region_id]
		for neighbor_id in region["neighbors"]:
			var neighbor: Dictionary = regions[neighbor_id]
			if not neighbor["neighbors"].has(region_id):
				return false

	return _is_valid_country_region_references(countries, regions)


static func _is_valid_regional_data(
	data: Dictionary,
	countries: Dictionary
) -> bool:
	if data.get("schema_version") != 1:
		return false
	if not _is_valid_regional_source(data.get("source")):
		return false
	var region_records: Variant = data.get("regions")
	if region_records is not Array or region_records.is_empty():
		return false

	var regions: Dictionary = {}
	for region_record in region_records:
		if region_record is not Dictionary:
			return false
		var region_id: Variant = region_record.get("id")
		if not _is_region_id(region_id) or regions.has(region_id):
			return false
		if not _is_nonempty_string(region_record.get("display_name")):
			return false
		var country_id: Variant = region_record.get("country_id")
		if not _is_country_id(country_id) or not countries.has(country_id):
			return false
		if not _is_nonempty_string(region_record.get("source_feature_id")):
			return false
		if not _is_nonempty_string(region_record.get("source_feature_name")):
			return false
		if not _is_nonempty_string(region_record.get("source_feature_type")):
			return false
		if region_record.get("terrain") not in TERRAIN_TYPES:
			return false
		if region_record.get("terrain_status") != "unknown":
			return false
		if region_record.get("population_reference") != null:
			return false
		if region_record.get("population_reference_status") != "unknown":
			return false
		if not _is_country_id(
			region_record.get("political_owner_country_id")
		):
			return false
		if not countries.has(region_record["political_owner_country_id"]):
			return false
		if region_record["political_owner_country_id"] != country_id:
			return false
		if not _is_country_id(
			region_record.get("military_controller_country_id")
		):
			return false
		if not countries.has(region_record["military_controller_country_id"]):
			return false
		if not _is_string_array(region_record.get("neighbors")):
			return false
		var seen_neighbors: Dictionary = {}
		for neighbor_id in region_record["neighbors"]:
			if not _is_region_id(neighbor_id):
				return false
			if neighbor_id == region_id or seen_neighbors.has(neighbor_id):
				return false
			seen_neighbors[neighbor_id] = true
		if not _is_geographic_center(region_record.get("center")):
			return false
		if not GeographicGeometry.is_valid_geometry(
			region_record.get("geometry")
		):
			return false
		regions[region_id] = region_record

	for region_id in regions.keys():
		var region: Dictionary = regions[region_id]
		for neighbor_id in region["neighbors"]:
			if not regions.has(neighbor_id):
				return false
			var neighbor: Dictionary = regions[neighbor_id]
			if not neighbor["neighbors"].has(region_id):
				return false
			if not GeographicGeometry.has_shared_boundary(
				region["geometry"],
				neighbor["geometry"]
			):
				return false

	return _is_valid_country_regional_references(countries, regions)


static func _is_valid_regional_source(source: Variant) -> bool:
	if not _is_valid_source(source):
		return false
	return (
		_is_nonempty_string(source.get("feature_selection"))
		and _is_nonempty_string(source.get("neighbor_method"))
	)


static func _is_valid_country_regional_references(
	countries: Dictionary,
	regions: Dictionary
) -> bool:
	var referenced_regions: Dictionary = {}
	for country_id in countries.keys():
		var country: Dictionary = countries[country_id]
		var region_refs: Array = country["regional_territory_refs"]
		var seen_refs: Dictionary = {}
		for region_id in region_refs:
			if not regions.has(region_id) or seen_refs.has(region_id):
				return false
			if regions[region_id]["country_id"] != country_id:
				return false
			if referenced_regions.has(region_id):
				return false
			seen_refs[region_id] = true
			referenced_regions[region_id] = true
	return referenced_regions.size() == regions.size()


static func _normalize_regional_regions(region_records: Array) -> Dictionary:
	var regions: Dictionary = {}
	for region_record in region_records:
		regions[region_record["id"]] = region_record.duplicate(true)
	return regions


static func _is_valid_source(source: Variant) -> bool:
	if source is not Dictionary:
		return false
	var required_string_fields: Array[String] = [
		"dataset_name",
		"dataset_version",
		"source_url",
		"raw_source_url",
		"license",
		"license_url",
		"resolution",
		"simplification",
		"coordinate_system",
		"coordinate_order",
	]
	for field in required_string_fields:
		if not _is_nonempty_string(source.get(field)):
			return false
	return source["license"] == "Public Domain"


static func _is_valid_country_region_references(
	countries: Dictionary,
	regions: Dictionary
) -> bool:
	var referenced_regions: Dictionary = {}
	for country_id in countries.keys():
		var country: Dictionary = countries[country_id]
		var region_refs: Array = country["geographic_region_refs"]
		for region_id in region_refs:
			if not regions.has(region_id):
				return false
			if referenced_regions.has(region_id):
				return false
			var region: Dictionary = regions[region_id]
			if region["country_id"] != country_id:
				return false
			var country_territory_refs: Array = country[
				"controlled_territory_refs"
			]
			var region_territory_refs: Array = region["territory_refs"]
			if country_territory_refs.size() != region_territory_refs.size():
				return false
			for territory_id in country_territory_refs:
				if not region_territory_refs.has(territory_id):
					return false
			referenced_regions[region_id] = true
	return referenced_regions.size() == regions.size()


static func _is_geographic_center(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	var longitude: Variant = value.get("longitude")
	var latitude: Variant = value.get("latitude")
	if longitude is not float and longitude is not int:
		return false
	if latitude is not float and latitude is not int:
		return false
	return GeographicProjection.is_valid_coordinate(
		float(longitude),
		float(latitude)
	)


static func _is_country_id(value: Variant) -> bool:
	if value is not String:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[a-z]{3}$")
	return regex.search(value) != null


static func _is_region_id(value: Variant) -> bool:
	if value is not String:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^region_[a-z][a-z0-9_]*$")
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
