class_name EconomySimulation
extends RefCounted

signal economy_updated(country_id: String)
signal industry_constructed(country_id: String, industry_id: String)
signal economy_error(message: String)

const PRODUCTION_INTERVAL_SECONDS: int = 3600
const DAILY_INTERVAL_SECONDS: int = 86400

var economy_data: EconomyData = EconomyData.new()
var production_system: ProductionSystem = ProductionSystem.new()
var market_system: MarketSystem = MarketSystem.new()
var government_finance: GovernmentFinance = GovernmentFinance.new()
var world_simulation: WorldSimulation = null
var ready: bool = false


func _init(data_directory: String = "res://data") -> void:
	ready = economy_data.load_definitions(data_directory)


func initialize_new_game(
	state: GameState,
	new_world_simulation: WorldSimulation
) -> bool:
	if not ready:
		push_error("Economic definitions are not ready.")
		return false
	if state == null or new_world_simulation == null:
		push_error("Economy initialization requires world state.")
		return false
	if not new_world_simulation.is_ready():
		push_error("World simulation is not ready.")
		return false

	for country_id in state.get_country_ids():
		if not new_world_simulation.is_valid_country_id(country_id):
			push_error("Economy country does not exist in world data.")
			return false
	for country_id in economy_data.get_starting_economies().keys():
		var starting_economy: Dictionary = economy_data.get_starting_economy(
			String(country_id)
		)
		for starting_industry in starting_economy["starting_industries"]:
			var region_id: String = starting_industry["region_id"]
			if (
				not region_id.is_empty()
				and not new_world_simulation.is_valid_regional_territory_id(
					region_id
				)
			):
				push_error("Economy region does not exist in world data.")
				return false

	world_simulation = new_world_simulation
	if not state.initialize_economy_state(economy_data.get_definitions()):
		return false
	if not is_valid_runtime_state(state):
		push_error("Initialized economy state failed validation.")
		return false
	return true


func is_valid_runtime_state(state: GameState) -> bool:
	if state == null:
		return false
	return economy_data.is_valid_runtime_economic_state(
		state.economic_state,
		state.countries
	)


# GameManager holds validated records. Between events only the timers change.
func advance_clock(state: GameState, seconds: int) -> bool:
	for record in state.economic_state.values():
		var tick: Dictionary = record.tick_schedule
		if tick.production_accumulator_seconds + seconds >= PRODUCTION_INTERVAL_SECONDS or maxf(
			tick.market_accumulator_seconds, tick.finance_accumulator_seconds
		) + seconds >= DAILY_INTERVAL_SECONDS:
			return advance(state, seconds)
	for record in state.economic_state.values():
		_advance_country(record, seconds)
	return true


func advance(state: GameState, elapsed_seconds: int) -> bool:
	if not ready:
		push_error("Economic definitions are not ready.")
		return false
	if state == null:
		push_error("Cannot advance economy without game state.")
		return false
	if elapsed_seconds < 0:
		push_error("Economic elapsed time cannot be negative.")
		return false
	if elapsed_seconds == 0:
		return true

	var economic_copy: Dictionary[String, Dictionary] = (
		state.get_economic_state_copy()
	)
	var country_ids: Array[String] = state.get_country_ids()
	country_ids.sort()

	for country_id in country_ids:
		var economic_record: Dictionary = economic_copy[country_id]
		_advance_country(economic_record, elapsed_seconds)

	if not economy_data.is_valid_runtime_economic_state(
		economic_copy,
		state.countries
	):
		push_error("Economic tick produced invalid state.")
		return false

	state.replace_economic_state(economic_copy)
	for country_id in country_ids:
		economy_updated.emit(country_id)
	return true


func construct_industry(
	state: GameState,
	country_id: String,
	industry_type_id: String,
	ownership: String,
	request_id: String,
	region_id: String = ""
) -> bool:
	return _construct(state,country_id,industry_type_id,ownership,request_id,region_id,false)

func invest_in_shortage(state: GameState, country: String, plant: String, floor_cash: int) -> bool:
	if not ready or not state.economic_state.has(country) or country in state.player_controlled_country_ids:
		return false
	var spec := economy_data.get_industry_type(plant)
	var e: Dictionary = state.economic_state[country]
	if spec.is_empty() or e.treasury<floor_cash+spec.construction_cost_milli or e.unemployment<spec.workforce_required:
		return false
	if not spec.outputs.any(func(o): return e.shortages.get(o.good_id,0)>0):
		return false
	for item in spec.construction_inputs:
		if e.inventories[item.good_id]<item.quantity_milli:
			return false
	var request := "investment_%s_%s_%d"%[country,plant,state.simulation_unix_time]
	if request in e.processed_construction_request_ids:
		return false
	return _construct(state,country,plant,"government",request,"",true)

func _construct(state: GameState, country_id: String, industry_type_id: String, ownership: String, request_id: String, region_id: String, autonomous: bool) -> bool:
	if not ready:
		push_error("Economic definitions are not ready.")
		return false
	if state == null:
		push_error("Cannot construct industry without game state.")
		return false
	if not state.countries.has(country_id):
		push_error("Invalid construction country: " + country_id)
		return false
	if autonomous==state.player_controlled_country_ids.has(country_id):
		push_error("Construction country is not player controlled.")
		return false
	if not economy_data.get_industry_types().has(industry_type_id):
		push_error("Invalid industry type: " + industry_type_id)
		return false
	if ownership != "private" and ownership != "government":
		push_error("Invalid industry ownership: " + ownership)
		return false
	if request_id.is_empty():
		push_error("Construction request ID cannot be empty.")
		return false
	if (
		not region_id.is_empty()
		and (
			world_simulation == null
			or not world_simulation.is_valid_regional_territory_id(region_id)
		)
	):
		push_error("Invalid construction region: " + region_id)
		return false

	var economic_copy: Dictionary[String, Dictionary] = (
		state.get_economic_state_copy()
	)
	var economic_record: Dictionary = economic_copy[country_id]
	var processed_request_ids: Array = economic_record[
		"processed_construction_request_ids"
	]
	if processed_request_ids.has(request_id):
		push_error("Duplicate construction request: " + request_id)
		return false

	var industry_type: Dictionary = economy_data.get_industry_type(
		industry_type_id
	)
	if not industry_type["ownership_categories"].has(ownership):
		push_error("Industry does not allow ownership category.")
		return false

	var construction_cost: int = int(
		industry_type["construction_cost_milli"]
	)
	var treasury: int = int(economic_record["treasury"])
	if treasury < construction_cost:
		push_error("Insufficient treasury for construction.")
		return false

	var inventories: Dictionary = economic_record["inventories"]
	for construction_input in industry_type["construction_inputs"]:
		var good_id: String = construction_input["good_id"]
		var quantity_milli: int = int(construction_input["quantity_milli"])
		if int(inventories[good_id]) < quantity_milli:
			push_error("Insufficient construction material: " + good_id)
			return false

	var industry_id: String = _create_industry_id(
		economic_record["industries"],
		country_id,
		industry_type_id
	)
	var new_inventories: Dictionary = inventories.duplicate(true)
	for construction_input in industry_type["construction_inputs"]:
		var good_id: String = construction_input["good_id"]
		new_inventories[good_id] -= int(construction_input["quantity_milli"])

	var new_industries: Dictionary = economic_record["industries"].duplicate(
		true
	)
	new_industries[industry_id] = {
		"id": industry_id,
		"type_id": industry_type_id,
		"country_id": country_id,
		"region_id": region_id,
		"capacity_milli": int(industry_type["capacity_milli"]),
		"efficiency_milli": 1000,
		"workforce_required": int(industry_type["workforce_required"]),
		"ownership": ownership,
		"operating_status": "operating",
		"allocated_workforce": 0,
		"production_rate_milli": 0,
		"consumption_rates": _create_zero_goods_map(),
	}

	var new_processed_request_ids: Array = processed_request_ids.duplicate()
	new_processed_request_ids.append(request_id)
	economic_record["treasury"] = treasury - construction_cost
	economic_record["inventories"] = new_inventories
	economic_record["industries"] = new_industries
	economic_record[
		"processed_construction_request_ids"
	] = new_processed_request_ids

	if not economy_data.is_valid_runtime_economic_state(
		economic_copy,
		state.countries
	):
		push_error("Construction produced invalid economy state.")
		return false

	state.replace_economic_state(economic_copy)
	industry_constructed.emit(country_id, industry_id)
	economy_updated.emit(country_id)
	return true


func get_economy_summary(state: GameState, country_id: String) -> Dictionary:
	if state == null or not state.countries.has(country_id):
		return {}
	var economic_record: Dictionary = state.economic_state.get(country_id, {})
	if economic_record.is_empty():
		return {}
	return economic_record.duplicate(true)


func get_available_industry_types() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for industry_type_id in economy_data.get_industry_type_ids():
		result.append(
			economy_data.get_industry_type(industry_type_id).duplicate(true)
		)
	return result


func get_good_definition(good_id: String) -> Dictionary:
	return economy_data.get_good(good_id).duplicate(true)


func get_data_definitions() -> Dictionary:
	return economy_data.get_definitions()


func is_ready() -> bool:
	return ready


func _advance_country(
	economic_record: Dictionary,
	elapsed_seconds: int
) -> void:
	var tick_schedule: Dictionary = economic_record["tick_schedule"]
	var remaining_seconds: int = elapsed_seconds

	while remaining_seconds > 0:
		var next_production_seconds: int = (
			PRODUCTION_INTERVAL_SECONDS
			- int(tick_schedule["production_accumulator_seconds"])
		)
		var next_market_seconds: int = (
			DAILY_INTERVAL_SECONDS
			- int(tick_schedule["market_accumulator_seconds"])
		)
		var next_finance_seconds: int = (
			DAILY_INTERVAL_SECONDS
			- int(tick_schedule["finance_accumulator_seconds"])
		)
		var next_event_seconds: int = mini(
			next_production_seconds,
			mini(next_market_seconds, next_finance_seconds)
		)

		if next_event_seconds > remaining_seconds:
			tick_schedule["production_accumulator_seconds"] += remaining_seconds
			tick_schedule["market_accumulator_seconds"] += remaining_seconds
			tick_schedule["finance_accumulator_seconds"] += remaining_seconds
			break

		tick_schedule["production_accumulator_seconds"] += next_event_seconds
		tick_schedule["market_accumulator_seconds"] += next_event_seconds
		tick_schedule["finance_accumulator_seconds"] += next_event_seconds
		remaining_seconds -= next_event_seconds

		if tick_schedule["production_accumulator_seconds"] >= (
			PRODUCTION_INTERVAL_SECONDS
		):
			production_system.process_hour(economic_record, economy_data)
			tick_schedule["production_accumulator_seconds"] -= (
				PRODUCTION_INTERVAL_SECONDS
			)
		if tick_schedule["market_accumulator_seconds"] >= (
			DAILY_INTERVAL_SECONDS
		):
			market_system.process_day(economic_record, economy_data)
			tick_schedule["market_accumulator_seconds"] -= (
				DAILY_INTERVAL_SECONDS
			)
		if tick_schedule["finance_accumulator_seconds"] >= (
			DAILY_INTERVAL_SECONDS
		):
			government_finance.process_day(economic_record, economy_data)
			tick_schedule["finance_accumulator_seconds"] -= (
				DAILY_INTERVAL_SECONDS
			)


func _create_industry_id(
	industries: Dictionary,
	country_id: String,
	industry_type_id: String
) -> String:
	var sequence: int = 1
	var industry_id: String = ""
	while true:
		industry_id = "industry_%s_%s_%03d" % [
			country_id,
			industry_type_id,
			sequence,
		]
		if not industries.has(industry_id):
			return industry_id
		sequence += 1
	return ""


func _create_zero_goods_map() -> Dictionary:
	var result: Dictionary = {}
	for good_id in economy_data.get_good_ids():
		result[good_id] = 0
	return result
