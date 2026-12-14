class_name EconomyData
extends RefCounted

const QUANTITY_SCALE: int = 1000
const MONEY_SCALE: int = 1000
const PERCENT_SCALE: int = 1000

var goods: Dictionary = {}
var industry_types: Dictionary = {}
var starting_economies: Dictionary = {}
var ready: bool = false


func load_definitions(data_directory: String) -> bool:
	var goods_data: Dictionary = _load_json(
		data_directory.path_join("economic_goods.json")
	)
	if goods_data.is_empty() or not _is_valid_goods_data(goods_data):
		push_error("Could not load valid economic goods.")
		return false

	var industry_data: Dictionary = _load_json(
		data_directory.path_join("industry_types.json")
	)
	if industry_data.is_empty() or not _is_valid_industry_data(
		industry_data,
		goods_data["goods"]
	):
		push_error("Could not load valid industry definitions.")
		return false

	var starting_data: Dictionary = _load_json(
		data_directory.path_join("economic_starting_conditions.json")
	)
	if starting_data.is_empty() or not _is_valid_starting_data(
		starting_data,
		goods_data["goods"],
		industry_data["industry_types"]
	):
		push_error("Could not load valid starting economies.")
		return false

	goods = goods_data["goods"]
	industry_types = industry_data["industry_types"]
	starting_economies = starting_data["countries"]
	ready = true
	return true


func get_definitions() -> Dictionary:
	return {
		"goods": goods,
		"industry_types": industry_types,
		"starting_economies": starting_economies,
	}


func get_goods() -> Dictionary:
	return goods


func get_industry_types() -> Dictionary:
	return industry_types


func get_starting_economies() -> Dictionary:
	return starting_economies


func get_good(good_id: String) -> Dictionary:
	return goods.get(good_id, {})


func get_industry_type(industry_type_id: String) -> Dictionary:
	return industry_types.get(industry_type_id, {})


func get_starting_economy(country_id: String) -> Dictionary:
	return starting_economies.get(country_id, {})


func get_good_ids() -> Array[String]:
	var result: Array[String] = []
	for good_id in goods.keys():
		result.append(String(good_id))
	return result


func get_industry_type_ids() -> Array[String]:
	var result: Array[String] = []
	for industry_type_id in industry_types.keys():
		result.append(String(industry_type_id))
	return result


func is_ready() -> bool:
	return ready


func is_valid_runtime_economic_state(
	economic_state: Dictionary,
	countries: Dictionary
) -> bool:
	if economic_state.is_empty() or economic_state.size() != countries.size():
		return false
	for country_id in countries.keys():
		if not economic_state.has(country_id):
			return false
		var record: Variant = economic_state[country_id]
		if not _is_economic_record(record, countries, country_id):
			return false
	return true


static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Economic data file does not exist: " + path)
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Could not open economic data file: " + path)
		return {}
	var json_text: String = file.get_as_text()
	file.close()
	var parsed_data: Variant = JSON.parse_string(json_text)
	if parsed_data is not Dictionary:
		push_error("Economic data file contains invalid JSON: " + path)
		return {}
	return parsed_data


static func _is_valid_goods_data(data: Dictionary) -> bool:
	if data.get("schema_version") != 1:
		return false
	var good_data: Variant = data.get("goods")
	if good_data is not Dictionary or good_data.is_empty():
		return false
	for good_id in good_data.keys():
		if not _is_identifier(good_id):
			return false
		var good: Variant = good_data[good_id]
		if good is not Dictionary:
			return false
		if good.get("id") != good_id:
			return false
		if not _is_nonempty_string(good.get("name")):
			return false
		if not _is_nonempty_string(good.get("category")):
			return false
		if not _is_positive_integer(good.get("reference_price_milli")):
			return false
		if not _is_nonempty_string(good.get("unit")):
			return false
		if not _is_nonempty_string(good.get("storage_behavior")):
			return false
		if not _is_positive_integer(good.get("storage_capacity_milli")):
			return false
		if not _is_valid_price_ratio(good.get("min_price_ratio_milli")):
			return false
		if not _is_valid_price_ratio(good.get("max_price_ratio_milli")):
			return false
		if good["min_price_ratio_milli"] >= good["max_price_ratio_milli"]:
			return false
		if not _is_valid_ratio(good.get("market_sensitivity_milli")):
			return false
	return true


static func _is_valid_industry_data(
	data: Dictionary,
	goods: Dictionary
) -> bool:
	if data.get("schema_version") != 1:
		return false
	var industry_data: Variant = data.get("industry_types")
	if industry_data is not Dictionary or industry_data.is_empty():
		return false
	for industry_type_id in industry_data.keys():
		if not _is_identifier(industry_type_id):
			return false
		var industry: Variant = industry_data[industry_type_id]
		if industry is not Dictionary:
			return false
		if industry.get("id") != industry_type_id:
			return false
		if not _is_nonempty_string(industry.get("name")):
			return false
		if not _is_recipe_array(industry.get("inputs"), goods):
			return false
		if not _is_recipe_array(industry.get("outputs"), goods):
			return false
		if industry["outputs"].is_empty():
			return false
		if not _is_positive_integer(industry.get("capacity_milli")):
			return false
		if not _is_nonnegative_integer(industry.get("workforce_required")):
			return false
		if not _is_nonnegative_integer(industry.get("construction_cost_milli")):
			return false
		if not _is_nonnegative_integer(industry.get("operating_cost_milli")):
			return false
		if not _is_recipe_array(
			industry.get("construction_inputs"),
			goods
		):
			return false
		var ownership_categories: Variant = industry.get("ownership_categories")
		if ownership_categories is not Array or ownership_categories.is_empty():
			return false
		for ownership in ownership_categories:
			if ownership != "private" and ownership != "government":
				return false
	return true


static func _is_valid_starting_data(
	data: Dictionary,
	goods: Dictionary,
	industry_types: Dictionary
) -> bool:
	if data.get("schema_version") != 1:
		return false
	var country_data: Variant = data.get("countries")
	if country_data is not Dictionary or country_data.is_empty():
		return false
	for country_id in country_data.keys():
		if not _is_country_id(country_id):
			return false
		var country: Variant = country_data[country_id]
		if country is not Dictionary:
			return false
		if country.get("country_id") != country_id:
			return false
		if not _is_valid_ratio(country.get("workforce_ratio_milli")):
			return false
		if not _is_valid_ratio(country.get("tax_rate_milli")):
			return false
		if not _is_valid_ratio(country.get("spending_level_milli")):
			return false
		if not _is_valid_ratio(country.get("subsidy_level_milli")):
			return false
		if not _is_goods_quantity_map(country.get("starting_inventories"), goods):
			return false
		var starting_industries: Variant = country.get("starting_industries")
		if starting_industries is not Array:
			return false
		var seen_industry_ids: Dictionary = {}
		for industry in starting_industries:
			if industry is not Dictionary:
				return false
			var industry_id: Variant = industry.get("id")
			if not _is_industry_id(industry_id) or seen_industry_ids.has(industry_id):
				return false
			seen_industry_ids[industry_id] = true
			if not industry_types.has(industry.get("type_id")):
				return false
			if industry.get("ownership") != "private" and industry.get("ownership") != "government":
				return false
			if not _is_valid_ratio(industry.get("efficiency_milli")):
				return false
			if not _is_positive_integer(industry.get("capacity_milli")):
				return false
			if not _is_nonempty_string(industry.get("region_id")):
				return false
	return true


func _is_economic_record(
	record: Variant,
	countries: Dictionary,
	country_id: String
) -> bool:
	if record is not Dictionary:
		return false
	if not _is_nonnegative_integer(record.get("population")):
		return false
	if not _is_nonnegative_integer(record.get("treasury")):
		return false
	if not _is_nonnegative_integer(record.get("available_workforce")):
		return false
	if not _is_nonnegative_integer(record.get("employed_workforce")):
		return false
	if not _is_nonnegative_integer(record.get("unemployment")):
		return false
	if record["employed_workforce"] + record["unemployment"] != record["available_workforce"]:
		return false
	if not _is_goods_quantity_map(record.get("inventories"), goods):
		return false
	if not _is_goods_quantity_map(record.get("production_rates"), goods):
		return false
	if not _is_goods_quantity_map(record.get("consumption_rates"), goods):
		return false
	if not _is_goods_quantity_map(record.get("shortages"), goods):
		return false
	if not _is_goods_quantity_map(record.get("surpluses"), goods):
		return false
	if not _is_goods_quantity_map(record.get("storage_limits"), goods):
		return false
	if not _is_industries_map(
		record.get("industries"),
		countries,
		country_id
	):
		return false
	if not _is_markets_map(record.get("markets")):
		return false
	if not _is_government_record(record.get("government")):
		return false
	if not _is_tick_schedule(record.get("tick_schedule")):
		return false
	if not _is_string_array(record.get("processed_construction_request_ids")):
		return false
	return true


func _is_industries_map(
	value: Variant,
	countries: Dictionary,
	country_id: String
) -> bool:
	if value is not Dictionary:
		return false
	for industry_id in value.keys():
		if not _is_industry_id(industry_id):
			return false
		var industry: Variant = value[industry_id]
		if industry is not Dictionary:
			return false
		if industry.get("id") != industry_id:
			return false
		if not industry_types.has(industry.get("type_id")):
			return false
		if not _is_country_id(industry.get("country_id")):
			return false
		if not countries.has(industry["country_id"]):
			return false
		if industry["country_id"] != country_id:
			return false
		if industry.get("region_id") is not String:
			return false
		if not _is_nonnegative_integer(industry.get("capacity_milli")):
			return false
		if not _is_valid_ratio(industry.get("efficiency_milli")):
			return false
		if not _is_nonnegative_integer(industry.get("workforce_required")):
			return false
		if industry.get("ownership") != "private" and industry.get("ownership") != "government":
			return false
		if industry.get("operating_status") not in [
			"operating",
			"limited",
			"idle",
		]:
			return false
		if not _is_nonnegative_integer(industry.get("allocated_workforce")):
			return false
		if not _is_nonnegative_integer(industry.get("production_rate_milli")):
			return false
		if not _is_goods_quantity_map(
			industry.get("consumption_rates"),
			goods
		):
			return false
	return true


func _is_markets_map(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	for good_id in value.keys():
		if not goods.has(good_id):
			return false
		var market: Variant = value[good_id]
		if market is not Dictionary:
			return false
		if not _is_positive_integer(market.get("reference_price_milli")):
			return false
		if not _is_positive_integer(market.get("current_price_milli")):
			return false
		var good: Dictionary = goods[good_id]
		var min_price: int = _multiply_div(
			int(good["reference_price_milli"]),
			int(good["min_price_ratio_milli"]),
			1000
		)
		var max_price: int = _multiply_div(
			int(good["reference_price_milli"]),
			int(good["max_price_ratio_milli"]),
			1000
		)
		if (
			int(market["current_price_milli"]) < min_price
			or int(market["current_price_milli"]) > max_price
		):
			return false
		if not _is_nonnegative_integer(market.get("supply_milli")):
			return false
		if not _is_nonnegative_integer(market.get("demand_milli")):
			return false
		if market.get("status") not in ["balanced", "shortage", "surplus"]:
			return false
	return true


static func _is_government_record(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	if not _is_valid_ratio(value.get("tax_rate_milli")):
		return false
	if not _is_valid_ratio(value.get("spending_level_milli")):
		return false
	if not _is_valid_ratio(value.get("subsidy_level_milli")):
		return false
	if not _is_nonnegative_integer(value.get("tax_revenue_milli")):
		return false
	if not _is_nonnegative_integer(value.get("government_spending_milli")):
		return false
	if not _is_nonnegative_integer(value.get("industrial_subsidies_milli")):
		return false
	if not _is_nonnegative_integer(value.get("government_operating_costs_milli")):
		return false
	if not _is_integer(value.get("budget_balance_milli")):
		return false
	if not _is_nonnegative_integer(
		value.get("government_spending_paid_milli")
	):
		return false
	if not _is_nonnegative_integer(
		value.get("mandatory_obligations_milli")
	):
		return false
	if not _is_nonnegative_integer(
		value.get("mandatory_obligations_paid_milli")
	):
		return false
	if not _is_nonnegative_integer(
		value.get("unmet_mandatory_obligations_milli")
	):
		return false
	if not _is_nonnegative_integer(
		value.get("unmet_discretionary_obligations_milli")
	):
		return false
	if not _is_nonnegative_integer(value.get("unmet_obligations_milli")):
		return false
	return true


static func _is_tick_schedule(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	if not _is_nonnegative_integer(
		value.get("production_accumulator_seconds")
	):
		return false
	if not _is_nonnegative_integer(
		value.get("market_accumulator_seconds")
	):
		return false
	if not _is_nonnegative_integer(
		value.get("finance_accumulator_seconds")
	):
		return false
	if value["production_accumulator_seconds"] >= 3600:
		return false
	if value["market_accumulator_seconds"] >= 86400:
		return false
	if value["finance_accumulator_seconds"] >= 86400:
		return false
	return true


static func _is_goods_quantity_map(value: Variant, good_data: Dictionary) -> bool:
	if value is not Dictionary:
		return false
	if value.size() != good_data.size():
		return false
	for good_id in good_data.keys():
		if not value.has(good_id):
			return false
		if not _is_nonnegative_integer(value[good_id]):
			return false
	return true


static func _is_recipe_array(value: Variant, goods: Dictionary) -> bool:
	if value is not Array:
		return false
	var seen: Dictionary = {}
	for recipe_item in value:
		if recipe_item is not Dictionary:
			return false
		var good_id: Variant = recipe_item.get("good_id")
		if not goods.has(good_id) or seen.has(good_id):
			return false
		seen[good_id] = true
		if not _is_positive_integer(recipe_item.get("quantity_milli")):
			return false
	return true


static func _is_string_array(value: Variant) -> bool:
	if value is not Array:
		return false
	for item in value:
		if item is not String:
			return false
	return true


static func _is_identifier(value: Variant) -> bool:
	if value is not String:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[a-z][a-z0-9_]*$")
	return regex.search(value) != null


static func _is_industry_id(value: Variant) -> bool:
	if value is not String:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^industry_[a-z0-9_]+$")
	return regex.search(value) != null


static func _is_country_id(value: Variant) -> bool:
	if value is not String:
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("^[a-z]{3}$")
	return regex.search(value) != null


static func _is_nonempty_string(value: Variant) -> bool:
	return value is String and not value.is_empty()


static func _is_positive_integer(value: Variant) -> bool:
	return _is_nonnegative_integer(value) and value > 0


static func _is_nonnegative_integer(value: Variant) -> bool:
	if value is int:
		return value >= 0
	if value is float:
		return value >= 0.0 and is_equal_approx(value, floor(value))
	return false


static func _is_integer(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		return is_equal_approx(value, floor(value))
	return false


static func _is_valid_ratio(value: Variant) -> bool:
	return _is_nonnegative_integer(value) and value <= PERCENT_SCALE


static func _is_valid_price_ratio(value: Variant) -> bool:
	return _is_nonnegative_integer(value) and value <= 10000


static func _multiply_div(value: int, numerator: int, denominator: int) -> int:
	if denominator <= 0:
		return 0
	return int(float(value) * float(numerator) / float(denominator))
