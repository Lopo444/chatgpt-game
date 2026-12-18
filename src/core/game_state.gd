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
const Forces = preload("res://src/military/formations.gd")
const Mobilization = preload("res://src/military/mobilization.gd")
var depots := {}
var playback := {"speed":1,"pending":0.0}
const Command = preload("res://src/military/command_tree.gd")
var treaties := {}
var commands := {}
var formations := {}
var military_formation_refs: Array[String]:
	get:
		var ids: Array[String] = []
		ids.assign(formations.keys())
		return ids
var territorial_control: Dictionary[String, Dictionary] = {}
var battles := {}
var next_battle := 1
var battle_history := []
var occupations := {}
var engagement: Dictionary:
	get:
		return {} if active_battle_refs.is_empty() else battles[active_battle_refs[0]]

func engaged(id: String) -> bool:
	for battle in battles.values():
		if id in battle.participants or battle.waves.has(id):
			return true
	return false

var last_engagement := {}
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
	treaties = {}
	commands = {}
	formations = Forces.reserves(countries)
	depots = Mobilization.initial(countries)
	territorial_control = new_territorial_control
	battles = {}
	next_battle = 1
	battle_history = []
	occupations = {}
	last_engagement = {}
	active_battle_refs = new_active_battle_refs
	settings = new_settings
	return true


func initialize_economy_state(economy_definitions: Dictionary) -> bool:
	var goods: Variant = economy_definitions.get("goods")
	var industry_types: Variant = economy_definitions.get("industry_types")
	var starting_economies: Variant = economy_definitions.get(
		"starting_economies"
	)
	if (
		goods is not Dictionary
		or industry_types is not Dictionary
		or starting_economies is not Dictionary
	):
		push_error("Cannot initialize economy with invalid definitions.")
		return false

	var new_economic_state: Dictionary[String, Dictionary] = {}
	for country_id in countries.keys():
		var country_id_string: String = String(country_id)
		var old_record: Dictionary = economic_state.get(country_id_string, {})
		var starting_economy: Variant = starting_economies.get(
			country_id_string
		)
		if starting_economy is not Dictionary:
			push_error(
				"Missing starting economy for country: " + country_id_string
			)
			return false
		if not old_record.has("population") or not old_record.has("treasury"):
			push_error(
				"Missing legacy population or treasury for country: "
				+ country_id_string
			)
			return false

		var population: int = int(old_record["population"])
		var treasury: int = int(old_record["treasury"])
		var workforce_ratio: int = int(
			starting_economy["workforce_ratio_milli"]
		)
		var available_workforce: int = _multiply_div(
			population,
			workforce_ratio,
			1000
		)
		var inventories: Dictionary = _create_zero_goods_map(goods)
		var starting_inventories: Dictionary = starting_economy[
			"starting_inventories"
		]
		for good_id in starting_inventories.keys():
			inventories[good_id] = int(starting_inventories[good_id])

		var industries: Dictionary = {}
		for starting_industry in starting_economy["starting_industries"]:
			var industry_type: Dictionary = industry_types[
				starting_industry["type_id"]
			]
			var industry_id: String = starting_industry["id"]
			industries[industry_id] = {
				"id": industry_id,
				"type_id": starting_industry["type_id"],
				"country_id": country_id_string,
				"region_id": starting_industry["region_id"],
				"capacity_milli": int(starting_industry["capacity_milli"]),
				"efficiency_milli": int(
					starting_industry["efficiency_milli"]
				),
				"workforce_required": int(
					industry_type["workforce_required"]
				),
				"ownership": starting_industry["ownership"],
				"operating_status": "operating",
				"allocated_workforce": 0,
				"production_rate_milli": 0,
				"consumption_rates": _create_zero_goods_map(goods),
			}

		var markets: Dictionary = {}
		for good_id in goods.keys():
			var good: Dictionary = goods[good_id]
			var reference_price: int = int(good["reference_price_milli"])
			markets[String(good_id)] = {
				"reference_price_milli": reference_price,
				"current_price_milli": reference_price,
				"supply_milli": 0,
				"demand_milli": 0,
				"status": "balanced",
			}

		new_economic_state[country_id_string] = {
			"population": population,
			"treasury": treasury,
			"available_workforce": available_workforce,
			"employed_workforce": 0,
			"unemployment": available_workforce,
			"inventories": inventories,
			"production_rates": _create_zero_goods_map(goods),
			"consumption_rates": _create_zero_goods_map(goods),
			"shortages": _create_zero_goods_map(goods),
			"surpluses": _create_zero_goods_map(goods),
			"storage_limits": _create_storage_limits_map(goods),
			"industries": industries,
			"markets": markets,
			"government": {
				"tax_rate_milli": int(
					starting_economy["tax_rate_milli"]
				),
				"spending_level_milli": int(
					starting_economy["spending_level_milli"]
				),
				"subsidy_level_milli": int(
					starting_economy["subsidy_level_milli"]
				),
				"tax_revenue_milli": 0,
				"government_spending_milli": 0,
				"industrial_subsidies_milli": 0,
				"government_operating_costs_milli": 0,
				"government_spending_paid_milli": 0,
				"mandatory_obligations_milli": 0,
				"mandatory_obligations_paid_milli": 0,
				"unmet_mandatory_obligations_milli": 0,
				"unmet_discretionary_obligations_milli": 0,
				"unmet_obligations_milli": 0,
				"budget_balance_milli": 0,
			},
			"tick_schedule": {
				"production_accumulator_seconds": 0,
				"market_accumulator_seconds": 0,
				"finance_accumulator_seconds": 0,
			},
			"processed_construction_request_ids": [],
		}

	economic_state = new_economic_state
	return true


func get_economic_state_copy() -> Dictionary[String, Dictionary]:
	return economic_state.duplicate(true)


func replace_economic_state(new_economic_state: Dictionary) -> void:
	economic_state = new_economic_state


func advance_simulation(seconds: int) -> void:
	if seconds < 0:
		push_error("Simulation time cannot advance by a negative value.")
		return
	simulation_unix_time += seconds
	Forces.advance(formations, simulation_unix_time)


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
		"depots": depots.duplicate(true),
		"playback": playback.duplicate(),
		"treaties": treaties.duplicate(true),
		"commands": commands.duplicate(true),
		"formations": formations.duplicate(true),
		"military_formation_refs": military_formation_refs.duplicate(),
		"territorial_control": territorial_control.duplicate(true),
		"battles": battles.duplicate(true),
		"next_battle": next_battle,
		"battle_history": battle_history.duplicate(true),
		"occupations": occupations.duplicate(),
		"last_engagement": last_engagement.duplicate(true),
		"active_battle_refs": active_battle_refs.duplicate(),
		"settings": settings.duplicate(true),
	}


func from_dictionary(
	data: Dictionary,
	format_version: int = 8,
	economy_definitions: Dictionary = {}
) -> bool:
	if not is_valid_state_dictionary(data, format_version):
		return false

	var parsed_countries: Dictionary[String, Dictionary] = _parse_countries(
		data["countries"]
	)
	var parsed_player_country_ids: Array[String] = _parse_string_array(
		data["player_controlled_country_ids"]
	)
	var parsed_economic_state: Dictionary = _parse_dictionary(
		data["economic_state"]
	)
	var parsed_territorial_control: Dictionary[String, Dictionary] = (
		_parse_dictionary(data["territorial_control"])
	)
	var parsed_active_battle_refs: Array[String] = _parse_string_array(
		data["active_battle_refs"]
	)
	var parsed_settings: Dictionary = data["settings"].duplicate(true)
	var parsed_simulation_time: int = int(data["simulation_unix_time"])
	var parsed_selected_country_id: String = ""
	if format_version == 1:
		parsed_selected_country_id = parsed_player_country_ids[0]
	else:
		parsed_selected_country_id = data["selected_country_id"]

	if format_version < 3 and not _is_economic_state_map_v3(
		parsed_economic_state,
		parsed_countries
	):
		if economy_definitions.is_empty():
			parsed_economic_state = _migrate_legacy_economic_state(
				parsed_economic_state
			)
		else:
			var migration_state: GameState = GameState.new()
			migration_state.countries = parsed_countries
			migration_state.economic_state = parsed_economic_state
			if not migration_state.initialize_economy_state(
				economy_definitions
			):
				return false
			parsed_economic_state = migration_state.economic_state
	else:
		parsed_economic_state = _parse_economic_state(parsed_economic_state)
		if not economy_definitions.is_empty():
			var economy_data: EconomyData = EconomyData.new()
			economy_data.goods = economy_definitions["goods"]
			economy_data.industry_types = economy_definitions["industry_types"]
			if not economy_data.is_valid_runtime_economic_state(
				parsed_economic_state,
				parsed_countries
			):
				return false

	countries = parsed_countries
	player_controlled_country_ids = parsed_player_country_ids
	economic_state = parsed_economic_state
	depots = data.depots.duplicate(true) if format_version>=8 else Mobilization.initial(countries)
	for depot in depots.values():
		for item in ["dragoon","btr82at"]:
			if format_version<8 or not depot.stock.has(item):
				depot.stock[item] = 0
	playback = data.playback.duplicate() if format_version>=8 else {"speed":1,"pending":0.0}
	treaties = data.get("treaties",{}).duplicate(true) if format_version>=8 else {}
	commands = data.get("commands",{}).duplicate(true) if format_version>=8 else {}
	formations = data.formations.duplicate(true) if format_version >= 4 else Forces.reserves(countries)
	territorial_control = parsed_territorial_control
	if format_version == 4:
		Forces.migrate(formations,parsed_simulation_time,territorial_control)
	battles = data.battles.duplicate(true) if format_version>=7 else {}
	next_battle = int(data.get("next_battle",1)) if format_version>=7 else 1
	battle_history = data.battle_history.duplicate(true) if format_version>=7 else []
	occupations = data.occupations.duplicate() if format_version>=7 else {}
	if format_version==6 and not data.engagement.is_empty():
		battles["battle_campaign"] = data.engagement.duplicate(true)
		battles["battle_campaign"].waves = {}
	for record in battles.values():
		preload("res://src/military/engagement.gd").migrate(record,formations)
	last_engagement = data.last_engagement.duplicate(true) if format_version>=6 else {}
	active_battle_refs.assign(parsed_active_battle_refs if format_version>=6 else [])
	settings = parsed_settings
	simulation_unix_time = parsed_simulation_time
	selected_country_id = parsed_selected_country_id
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
	if format_version >= 2:
		required_keys.append("selected_country_id")
	if format_version not in [1,2,3,4,5,6,7,8]:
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
	if format_version >= 3:
		if not _is_economic_state_map_v3(
			data["economic_state"],
			data["countries"]
		):
			return false
	else:
		if (
			not _is_economic_state_map(data["economic_state"], data["countries"])
			and not _is_economic_state_map_v3(
				data["economic_state"],
				data["countries"]
			)
		):
			return false
	if not _is_reference_array(data["military_formation_refs"], "formation_"):
		return false
	if format_version >= 8:
		if not Mobilization.valid(data) or not Command.valid(data):
			return false
		var timing = data.get("playback")
		if not timing is Dictionary or not Forces.whole(timing.get("speed")) or int(timing.speed) not in SimulationClock.SPEED_MULTIPLIERS:
			return false
		if typeof(timing.get("pending")) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(timing.pending) or timing.pending<0 or timing.pending>1e9:
			return false
	if not Forces.Router.valid_treaties(data):
		return false
	if format_version >= 4 and not Forces.valid(data,format_version):
		return false
	if not _is_territorial_control_map(
		data["territorial_control"],
		data["countries"]
	):
		return false
	if not _is_reference_array(data["active_battle_refs"], "battle_"):
		return false
	if format_version>=7 and not preload("res://src/military/engagement.gd").valid_all(data):
		return false
	if format_version==6 and not preload("res://src/military/engagement.gd").valid(data):
		return false
	if not _is_settings_dictionary(data["settings"]):
		return false
	if format_version >= 2:
		if not _is_country_identifier(data["selected_country_id"]):
			return false
		if not data["countries"].has(data["selected_country_id"]):
			return false
		if not data["player_controlled_country_ids"].has(
			data["selected_country_id"]
		):
			return false

	return true


static func _is_economic_state_map_v3(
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
		if not _is_economic_record_v3(economic_record):
			return false
	return true


static func _is_economic_record_v3(record: Dictionary) -> bool:
	var required_keys: Array[String] = [
		"population",
		"treasury",
		"available_workforce",
		"employed_workforce",
		"unemployment",
		"inventories",
		"production_rates",
		"consumption_rates",
		"shortages",
		"surpluses",
		"storage_limits",
		"industries",
		"markets",
		"government",
		"tick_schedule",
		"processed_construction_request_ids",
	]
	for key in required_keys:
		if not record.has(key):
			return false
	if not _is_nonnegative_integer(record["population"]):
		return false
	if not _is_nonnegative_integer(record["treasury"]):
		return false
	if not _is_nonnegative_integer(record["available_workforce"]):
		return false
	if not _is_nonnegative_integer(record["employed_workforce"]):
		return false
	if not _is_nonnegative_integer(record["unemployment"]):
		return false
	if record["employed_workforce"] + record["unemployment"] != record["available_workforce"]:
		return false
	if not _is_nonnegative_integer_map(record["inventories"]):
		return false
	if not _is_nonnegative_integer_map(record["production_rates"]):
		return false
	if not _is_nonnegative_integer_map(record["consumption_rates"]):
		return false
	if not _is_nonnegative_integer_map(record["shortages"]):
		return false
	if not _is_nonnegative_integer_map(record["surpluses"]):
		return false
	if not _is_nonnegative_integer_map(record["storage_limits"]):
		return false
	if not _is_industries_map_v3(record["industries"]):
		return false
	if not _is_markets_map_v3(record["markets"]):
		return false
	if not _is_government_record_v3(record["government"]):
		return false
	if not _is_tick_schedule_v3(record["tick_schedule"]):
		return false
	if not _is_string_array(record["processed_construction_request_ids"]):
		return false
	return true


static func _is_industries_map_v3(value: Variant) -> bool:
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
		if not _is_nonempty_string(industry.get("type_id")):
			return false
		if not _is_country_identifier(industry.get("country_id")):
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
		if industry.get("operating_status") not in ["operating", "limited", "idle"]:
			return false
		if not _is_nonnegative_integer(industry.get("allocated_workforce")):
			return false
		if not _is_nonnegative_integer(industry.get("production_rate_milli")):
			return false
		if not _is_nonnegative_integer_map(industry.get("consumption_rates")):
			return false
	return true


static func _is_markets_map_v3(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	for good_id in value.keys():
		if not _is_good_id(good_id):
			return false
		var market: Variant = value[good_id]
		if market is not Dictionary:
			return false
		if not _is_positive_integer(market.get("reference_price_milli")):
			return false
		if not _is_positive_integer(market.get("current_price_milli")):
			return false
		if not _is_nonnegative_integer(market.get("supply_milli")):
			return false
		if not _is_nonnegative_integer(market.get("demand_milli")):
			return false
		if market.get("status") not in ["balanced", "shortage", "surplus"]:
			return false
	return true


static func _is_government_record_v3(value: Variant) -> bool:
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


static func _is_tick_schedule_v3(value: Variant) -> bool:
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


static func _is_nonnegative_integer_map(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	for key in value.keys():
		if not _is_good_id(key):
			return false
		if not _is_nonnegative_integer(value[key]):
			return false
	return true


static func _is_good_id(value: Variant) -> bool:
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


static func _is_positive_integer(value: Variant) -> bool:
	return _is_nonnegative_integer(value) and value > 0


static func _is_integer(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		return is_equal_approx(value, floor(value))
	return false


static func _is_valid_ratio(value: Variant) -> bool:
	return _is_nonnegative_integer(value) and value <= 1000


static func _migrate_legacy_economic_state(
	legacy_economic_state: Dictionary
) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for country_id in legacy_economic_state.keys():
		var record: Dictionary = legacy_economic_state[country_id]
		var population: int = int(record.get("population", 0))
		var treasury: int = int(record.get("treasury", 0))
		var available_workforce: int = _multiply_div(population, 450, 1000)
		result[String(country_id)] = {
			"population": population,
			"treasury": treasury,
			"available_workforce": available_workforce,
			"employed_workforce": 0,
			"unemployment": available_workforce,
			"inventories": {},
			"production_rates": {},
			"consumption_rates": {},
			"shortages": {},
			"surpluses": {},
			"storage_limits": {},
			"industries": {},
			"markets": {},
			"government": {
				"tax_rate_milli": 180,
				"spending_level_milli": 120,
				"subsidy_level_milli": 50,
				"tax_revenue_milli": 0,
				"government_spending_milli": 0,
				"industrial_subsidies_milli": 0,
				"government_operating_costs_milli": 0,
				"government_spending_paid_milli": 0,
				"mandatory_obligations_milli": 0,
				"mandatory_obligations_paid_milli": 0,
				"unmet_mandatory_obligations_milli": 0,
				"unmet_discretionary_obligations_milli": 0,
				"unmet_obligations_milli": 0,
				"budget_balance_milli": 0,
			},
			"tick_schedule": {
				"production_accumulator_seconds": 0,
				"market_accumulator_seconds": 0,
				"finance_accumulator_seconds": 0,
			},
			"processed_construction_request_ids": [],
		}
	return result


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


static func _is_string_array(value: Variant) -> bool:
	if value is not Array:
		return false
	for item in value:
		if item is not String:
			return false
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


static func _parse_economic_state(
	value: Dictionary
) -> Dictionary[String, Dictionary]:
	var result: Dictionary[String, Dictionary] = {}
	for country_id in value.keys():
		var source: Dictionary = value[country_id]
		result[String(country_id)] = {
			"population": int(source["population"]),
			"treasury": int(source["treasury"]),
			"available_workforce": int(source["available_workforce"]),
			"employed_workforce": int(source["employed_workforce"]),
			"unemployment": int(source["unemployment"]),
			"inventories": _parse_integer_map(source["inventories"]),
			"production_rates": _parse_integer_map(
				source["production_rates"]
			),
			"consumption_rates": _parse_integer_map(
				source["consumption_rates"]
			),
			"shortages": _parse_integer_map(source["shortages"]),
			"surpluses": _parse_integer_map(source["surpluses"]),
			"storage_limits": _parse_integer_map(source["storage_limits"]),
			"industries": _parse_industries(source["industries"]),
			"markets": _parse_markets(source["markets"]),
			"government": _parse_government(source["government"]),
			"tick_schedule": _parse_tick_schedule(source["tick_schedule"]),
			"processed_construction_request_ids": _parse_string_array(
				source["processed_construction_request_ids"]
			),
		}
	return result


static func _parse_integer_map(value: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key in value.keys():
		result[String(key)] = int(value[key])
	return result


static func _parse_industries(value: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for industry_id in value.keys():
		var source: Dictionary = value[industry_id]
		result[String(industry_id)] = {
			"id": source["id"],
			"type_id": source["type_id"],
			"country_id": source["country_id"],
			"region_id": source["region_id"],
			"capacity_milli": int(source["capacity_milli"]),
			"efficiency_milli": int(source["efficiency_milli"]),
			"workforce_required": int(source["workforce_required"]),
			"ownership": source["ownership"],
			"operating_status": source["operating_status"],
			"allocated_workforce": int(source["allocated_workforce"]),
			"production_rate_milli": int(source["production_rate_milli"]),
			"consumption_rates": _parse_integer_map(
				source["consumption_rates"]
			),
		}
	return result


static func _parse_markets(value: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for good_id in value.keys():
		var source: Dictionary = value[good_id]
		result[String(good_id)] = {
			"reference_price_milli": int(source["reference_price_milli"]),
			"current_price_milli": int(source["current_price_milli"]),
			"supply_milli": int(source["supply_milli"]),
			"demand_milli": int(source["demand_milli"]),
			"status": source["status"],
		}
	return result


static func _parse_government(value: Dictionary) -> Dictionary:
	return {
		"tax_rate_milli": int(value["tax_rate_milli"]),
		"spending_level_milli": int(value["spending_level_milli"]),
		"subsidy_level_milli": int(value["subsidy_level_milli"]),
		"tax_revenue_milli": int(value["tax_revenue_milli"]),
		"government_spending_milli": int(
			value["government_spending_milli"]
		),
		"industrial_subsidies_milli": int(
			value["industrial_subsidies_milli"]
		),
		"government_operating_costs_milli": int(
			value["government_operating_costs_milli"]
		),
		"government_spending_paid_milli": int(
			value["government_spending_paid_milli"]
		),
		"mandatory_obligations_milli": int(
			value["mandatory_obligations_milli"]
		),
		"mandatory_obligations_paid_milli": int(
			value["mandatory_obligations_paid_milli"]
		),
		"unmet_mandatory_obligations_milli": int(
			value["unmet_mandatory_obligations_milli"]
		),
		"unmet_discretionary_obligations_milli": int(
			value["unmet_discretionary_obligations_milli"]
		),
		"unmet_obligations_milli": int(
			value["unmet_obligations_milli"]
		),
		"budget_balance_milli": int(value["budget_balance_milli"]),
	}


static func _parse_tick_schedule(value: Dictionary) -> Dictionary:
	return {
		"production_accumulator_seconds": int(
			value["production_accumulator_seconds"]
		),
		"market_accumulator_seconds": int(
			value["market_accumulator_seconds"]
		),
		"finance_accumulator_seconds": int(
			value["finance_accumulator_seconds"]
		),
	}


static func _create_zero_goods_map(goods: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for good_id in goods.keys():
		result[String(good_id)] = 0
	return result


static func _create_storage_limits_map(goods: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for good_id in goods.keys():
		result[String(good_id)] = int(goods[good_id]["storage_capacity_milli"])
	return result


static func _multiply_div(value: int, numerator: int, denominator: int) -> int:
	if denominator <= 0:
		return 0
	return int(float(value) * float(numerator) / float(denominator))
