extends SceneTree


func _init() -> void:
	var failures: Array[String] = []

	_test_goods_and_industry_data(failures)
	_test_production(failures)
	_test_insufficient_and_partial_production(failures)
	_test_workforce_and_determinism(failures)
	_test_market(failures)
	_test_government_finance(failures)
	_test_construction(failures)
	_test_timing_and_speeds(failures)
	_test_save_load(failures)
	_test_benchmark(failures)

	if failures.is_empty():
		print("Economic simulation tests passed.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _test_goods_and_industry_data(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	var state: GameState = setup["state"] as GameState
	if not economy.is_ready():
		failures.append("Economic definitions did not load.")
		return
	if economy.economy_data.get_good_ids().size() != 12:
		failures.append("Expected twelve economic goods.")
	if economy.economy_data.get_industry_type_ids().size() != 12:
		failures.append("Expected twelve industry types.")
	if economy.economy_data.get_starting_economies().size() != 3:
		failures.append("Expected three starting economies.")

	var steel_mill: Dictionary = economy.economy_data.get_industry_type(
		"steel_mill"
	)
	if steel_mill["inputs"].size() != 3:
		failures.append("Steel-mill recipe inputs were incorrect.")
	if steel_mill["outputs"].size() != 1:
		failures.append("Steel-mill recipe outputs were incorrect.")
	if steel_mill["outputs"][0]["good_id"] != "steel":
		failures.append("Steel-mill output was incorrect.")

	var invalid_industry_state: Dictionary = state.economic_state.duplicate(
		true
	)
	var industry_id: String = invalid_industry_state["usa"]["industries"].keys()[0]
	invalid_industry_state["usa"]["industries"][industry_id]["id"] = "wrong_id"
	if economy.economy_data.is_valid_runtime_economic_state(
		invalid_industry_state,
		state.countries
	):
		failures.append("Industry ID mismatch was accepted.")

	var invalid_country_state: Dictionary = state.economic_state.duplicate(true)
	industry_id = invalid_country_state["usa"]["industries"].keys()[0]
	invalid_country_state["usa"]["industries"][industry_id]["country_id"] = "gbr"
	if economy.economy_data.is_valid_runtime_economic_state(
		invalid_country_state,
		state.countries
	):
		failures.append("Cross-country industry was accepted.")

	var invalid_price_state: Dictionary = state.economic_state.duplicate(true)
	invalid_price_state["usa"]["markets"]["iron_ore"]["current_price_milli"] = 1
	if economy.economy_data.is_valid_runtime_economic_state(
		invalid_price_state,
		state.countries
	):
		failures.append("Out-of-bounds market price was accepted.")


func _test_production(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var state: GameState = setup["state"] as GameState
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	_set_industries(
		state,
		economy,
		[
			{
				"id": "industry_usa_steel_mill_001",
				"type_id": "steel_mill",
				"capacity_milli": 1000,
				"efficiency_milli": 1000,
				"ownership": "private",
			},
		],
		{
			"iron_ore": 1000,
			"coal": 500,
			"electricity": 500,
		},
		1000
	)

	if not economy.advance(state, 3600):
		failures.append("Hourly production update failed.")
	var record: Dictionary = state.economic_state["usa"]
	var inventories: Dictionary = record["inventories"]
	if inventories["steel"] != 1000:
		failures.append("Steel-mill output was incorrect.")
	if inventories["iron_ore"] != 0:
		failures.append("Iron-ore input was not consumed.")
	if inventories["coal"] != 0:
		failures.append("Coal input was not consumed.")
	if inventories["electricity"] != 0:
		failures.append("Electricity input was not consumed.")
	if record["production_rates"]["steel"] != 1000:
		failures.append("Production rate was not recorded.")
	if record["consumption_rates"]["iron_ore"] != 1000:
		failures.append("Consumption rate was not recorded.")
	if record["industries"]["industry_usa_steel_mill_001"]["operating_status"] != "operating":
		failures.append("Operating industry status was incorrect.")


func _test_insufficient_and_partial_production(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var state: GameState = setup["state"] as GameState
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	_set_industries(
		state,
		economy,
		[
			{
				"id": "industry_usa_steel_mill_001",
				"type_id": "steel_mill",
				"capacity_milli": 1000,
				"efficiency_milli": 1000,
				"ownership": "private",
			},
		],
		{
			"iron_ore": 500,
			"coal": 500,
			"electricity": 500,
		},
		1000
	)
	economy.advance(state, 3600)
	var record: Dictionary = state.economic_state["usa"]
	if record["inventories"]["steel"] != 500:
		failures.append("Partial production did not produce half output.")
	if record["inventories"]["iron_ore"] != 0:
		failures.append("Partial production did not consume available iron ore.")
	if record["shortages"]["iron_ore"] != 500:
		failures.append("Partial production shortage calculation was incorrect.")

	var insufficient_setup: Dictionary = _create_setup(failures)
	var insufficient_state: GameState = insufficient_setup["state"] as GameState
	var insufficient_economy: EconomySimulation = (
		insufficient_setup["economy"] as EconomySimulation
	)
	_set_industries(
		insufficient_state,
		insufficient_economy,
		[
			{
				"id": "industry_usa_steel_mill_001",
				"type_id": "steel_mill",
				"capacity_milli": 1000,
				"efficiency_milli": 1000,
				"ownership": "private",
			},
		],
		{},
		1000
	)
	insufficient_economy.advance(insufficient_state, 3600)
	var insufficient_record: Dictionary = insufficient_state.economic_state["usa"]
	if insufficient_record["inventories"]["steel"] != 0:
		failures.append("Industry produced without inputs.")
	if insufficient_record["industries"]["industry_usa_steel_mill_001"]["operating_status"] != "idle":
		failures.append("Insufficient industry did not become idle.")

	var two_setup: Dictionary = _create_setup(failures)
	var two_state: GameState = two_setup["state"] as GameState
	var two_economy: EconomySimulation = two_setup["economy"] as EconomySimulation
	_set_industries(
		two_state,
		two_economy,
		[
			{
				"id": "industry_usa_steel_mill_001",
				"type_id": "steel_mill",
				"capacity_milli": 1000,
				"efficiency_milli": 1000,
				"ownership": "private",
			},
			{
				"id": "industry_usa_steel_mill_002",
				"type_id": "steel_mill",
				"capacity_milli": 1000,
				"efficiency_milli": 1000,
				"ownership": "private",
			},
		],
		{
			"iron_ore": 1000,
			"coal": 1000,
			"electricity": 1000,
		},
		1000
	)
	two_economy.advance(two_state, 3600)
	var two_record: Dictionary = two_state.economic_state["usa"]
	if two_record["inventories"]["steel"] != 1000:
		failures.append("Scarce inputs were consumed more than once.")
	if two_record["consumption_rates"]["iron_ore"] > 1000:
		failures.append("Input consumption exceeded available inventory.")
	if two_record["industries"]["industry_usa_steel_mill_001"]["production_rate_milli"] != 500:
		failures.append("Input allocation was order-dependent.")
	if two_record["industries"]["industry_usa_steel_mill_002"]["production_rate_milli"] != 500:
		failures.append("Input allocation was not proportional.")


func _test_workforce_and_determinism(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var state: GameState = setup["state"] as GameState
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	_set_industries(
		state,
		economy,
		[
			{
				"id": "industry_usa_steel_mill_001",
				"type_id": "steel_mill",
				"capacity_milli": 1000,
				"efficiency_milli": 1000,
				"ownership": "private",
			},
		],
		{
			"iron_ore": 1000,
			"coal": 1000,
			"electricity": 1000,
		},
		100
	)
	economy.advance(state, 3600)
	var record: Dictionary = state.economic_state["usa"]
	if record["inventories"]["steel"] != 555:
		failures.append("Workforce shortage did not reduce production.")
	if record["employed_workforce"] != 99:
		failures.append("Workforce was not allocated exactly once.")
	if record["unemployment"] != 1:
		failures.append("Unemployment calculation was incorrect.")

	var first_setup: Dictionary = _create_setup(failures)
	var second_setup: Dictionary = _create_setup(failures)
	var first_state: GameState = first_setup["state"] as GameState
	var second_state: GameState = second_setup["state"] as GameState
	var first_economy: EconomySimulation = first_setup["economy"] as EconomySimulation
	var second_economy: EconomySimulation = second_setup["economy"] as EconomySimulation
	for custom_state in [first_state, second_state]:
		_set_industries(
			custom_state,
			first_economy if custom_state == first_state else second_economy,
			[
				{
					"id": "industry_usa_steel_mill_001",
					"type_id": "steel_mill",
					"capacity_milli": 1000,
					"efficiency_milli": 1000,
					"ownership": "private",
				},
			],
			{
				"iron_ore": 1000,
				"coal": 500,
				"electricity": 500,
			},
			1000
		)
	first_economy.advance(first_state, 3600)
	second_economy.advance(second_state, 3600)
	if first_state.economic_state != second_state.economic_state:
		failures.append("Production calculations were not deterministic.")

	var ordered_setup: Dictionary = _create_setup(failures)
	var reversed_setup: Dictionary = _create_setup(failures)
	var ordered_state: GameState = ordered_setup["state"] as GameState
	var reversed_state: GameState = reversed_setup["state"] as GameState
	var ordered_economy: EconomySimulation = (
		ordered_setup["economy"] as EconomySimulation
	)
	var reversed_economy: EconomySimulation = (
		reversed_setup["economy"] as EconomySimulation
	)
	var ordered_industries: Array = [
		{
			"id": "industry_usa_steel_mill_001",
			"type_id": "steel_mill",
			"capacity_milli": 1000,
			"efficiency_milli": 1000,
			"ownership": "private",
		},
		{
			"id": "industry_usa_steel_mill_002",
			"type_id": "steel_mill",
			"capacity_milli": 1000,
			"efficiency_milli": 1000,
			"ownership": "private",
		},
	]
	var reversed_industries: Array = ordered_industries.duplicate(true)
	reversed_industries.reverse()
	_set_industries(
		ordered_state,
		ordered_economy,
		ordered_industries,
		{
			"iron_ore": 1000,
			"coal": 1000,
			"electricity": 1000,
		},
		1000
	)
	_set_industries(
		reversed_state,
		reversed_economy,
		reversed_industries,
		{
			"iron_ore": 1000,
			"coal": 1000,
			"electricity": 1000,
		},
		1000
	)
	ordered_economy.advance(ordered_state, 3600)
	reversed_economy.advance(reversed_state, 3600)
	if (
		ordered_state.economic_state["usa"]["production_rates"]
		!= reversed_state.economic_state["usa"]["production_rates"]
		or ordered_state.economic_state["usa"]["consumption_rates"]
		!= reversed_state.economic_state["usa"]["consumption_rates"]
	):
		failures.append("Industry iteration order changed aggregate results.")

	var prolonged_setup: Dictionary = _create_setup(failures)
	var prolonged_state: GameState = prolonged_setup["state"] as GameState
	var prolonged_economy: EconomySimulation = (
		prolonged_setup["economy"] as EconomySimulation
	)
	if not prolonged_economy.advance(prolonged_state, 86400 * 30):
		failures.append("Prolonged economic simulation failed.")
	if not prolonged_economy.is_valid_runtime_state(prolonged_state):
		failures.append("Prolonged economic simulation produced invalid state.")


func _test_market(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	var state: GameState = setup["state"] as GameState
	var record: Dictionary = state.economic_state["usa"]
	var market_system: MarketSystem = MarketSystem.new()
	var good: Dictionary = economy.economy_data.get_good("iron_ore")
	record["production_rates"]["iron_ore"] = 1000
	record["consumption_rates"]["iron_ore"] = 2000
	market_system.process_day(record, economy.economy_data)
	if record["markets"]["iron_ore"]["current_price_milli"] <= good["reference_price_milli"]:
		failures.append("Shortage did not increase price.")
	if record["markets"]["iron_ore"]["status"] != "shortage":
		failures.append("Market shortage status was incorrect.")

	record["markets"]["iron_ore"]["current_price_milli"] = int(
		good["reference_price_milli"]
	)
	record["production_rates"]["iron_ore"] = 2000
	record["consumption_rates"]["iron_ore"] = 1000
	market_system.process_day(record, economy.economy_data)
	if record["markets"]["iron_ore"]["current_price_milli"] >= good["reference_price_milli"]:
		failures.append("Surplus did not reduce price.")

	var max_price: int = _multiply_div(
		int(good["reference_price_milli"]),
		int(good["max_price_ratio_milli"]),
		1000
	)
	record["markets"]["iron_ore"]["current_price_milli"] = max_price
	record["production_rates"]["iron_ore"] = 0
	record["consumption_rates"]["iron_ore"] = 1000000
	market_system.process_day(record, economy.economy_data)
	if record["markets"]["iron_ore"]["current_price_milli"] != max_price:
		failures.append("Market price exceeded configured maximum.")


func _test_government_finance(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	var state: GameState = setup["state"] as GameState
	var record: Dictionary = state.economic_state["usa"]
	record["population"] = 340000000
	record["treasury"] = 100000
	record["government"]["tax_rate_milli"] = 180
	record["government"]["spending_level_milli"] = 120
	record["government"]["subsidy_level_milli"] = 50
	record["industries"] = {
		"industry_usa_iron_mine_001": {
			"id": "industry_usa_iron_mine_001",
			"type_id": "iron_mine",
			"country_id": "usa",
			"region_id": "",
			"capacity_milli": 1000,
			"efficiency_milli": 1000,
			"workforce_required": 100,
			"ownership": "government",
			"operating_status": "operating",
			"allocated_workforce": 0,
			"production_rate_milli": 0,
			"consumption_rates": _create_zero_goods_map(
				economy.economy_data.get_goods()
			),
		},
	}
	GovernmentFinance.new().process_day(record, economy.economy_data)
	if record["government"]["tax_revenue_milli"] != 61200:
		failures.append("Tax revenue calculation was incorrect.")
	if record["government"]["government_spending_milli"] != 40800:
		failures.append("Government spending calculation was incorrect.")
	if record["government"]["industrial_subsidies_milli"] != 50:
		failures.append("Industrial subsidy calculation was incorrect.")
	if record["government"]["government_operating_costs_milli"] != 1000:
		failures.append("Government operating cost calculation was incorrect.")
	if record["treasury"] != 119350:
		failures.append("Treasury budget balance was incorrect.")
	if record["government"]["government_spending_paid_milli"] != 40800:
		failures.append("Affordable discretionary spending was not paid.")
	if record["government"]["mandatory_obligations_paid_milli"] != 1050:
		failures.append("Mandatory obligations were not paid.")
	if record["government"]["unmet_obligations_milli"] != 0:
		failures.append("Affordable obligations recorded unmet obligations.")

	var insufficient_setup: Dictionary = _create_setup(failures)
	var insufficient_economy: EconomySimulation = (
		insufficient_setup["economy"] as EconomySimulation
	)
	var insufficient_state: GameState = (
		insufficient_setup["state"] as GameState
	)
	var insufficient_record: Dictionary = (
		insufficient_state.economic_state["usa"]
	)
	insufficient_record["population"] = 1000000
	insufficient_record["treasury"] = 500
	insufficient_record["government"]["tax_rate_milli"] = 0
	insufficient_record["government"]["spending_level_milli"] = 100
	insufficient_record["government"]["subsidy_level_milli"] = 0
	insufficient_record["industries"] = {
		"industry_usa_iron_mine_001": {
			"id": "industry_usa_iron_mine_001",
			"type_id": "iron_mine",
			"country_id": "usa",
			"region_id": "",
			"capacity_milli": 1000,
			"efficiency_milli": 1000,
			"workforce_required": 100,
			"ownership": "government",
			"operating_status": "operating",
			"allocated_workforce": 0,
			"production_rate_milli": 0,
			"consumption_rates": _create_zero_goods_map(
				insufficient_economy.economy_data.get_goods()
			),
		},
	}
	GovernmentFinance.new().process_day(
		insufficient_record,
		insufficient_economy.economy_data
	)
	if insufficient_record["treasury"] != 0:
		failures.append("Insufficient treasury was not clamped to zero.")
	if insufficient_record["government"]["unmet_mandatory_obligations_milli"] != 500:
		failures.append("Mandatory obligations were not recorded.")
	if insufficient_record["government"]["unmet_discretionary_obligations_milli"] != 100:
		failures.append("Discretionary spending was not rejected.")

	GovernmentFinance.new().process_day(
		insufficient_record,
		insufficient_economy.economy_data
	)
	if insufficient_record["government"]["unmet_mandatory_obligations_milli"] != 1000:
		failures.append("Repeated spending did not preserve unmet obligations.")
	if insufficient_record["government"]["unmet_discretionary_obligations_milli"] != 100:
		failures.append("Repeated discretionary spending changed.")


func _test_construction(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	var state: GameState = setup["state"] as GameState
	var record: Dictionary = state.economic_state["usa"]
	record["treasury"] = 1000000
	record["inventories"]["construction_materials"] = 10000
	var before_count: int = record["industries"].size()

	if not economy.construct_industry(
		state,
		"usa",
		"iron_mine",
		"government",
		"request_1",
		"region_usa_california"
	):
		failures.append("Valid industry construction failed.")
	record = state.economic_state["usa"]
	if record["treasury"] != 500000:
		failures.append("Construction treasury was not deducted exactly once.")
	if record["inventories"]["construction_materials"] != 9000:
		failures.append("Construction materials were not deducted exactly once.")
	if record["industries"].size() != before_count + 1:
		failures.append("Construction did not add an industry.")
	if not record["processed_construction_request_ids"].has("request_1"):
		failures.append("Construction request ID was not recorded.")

	var after_first: Dictionary = state.economic_state.duplicate(true)
	if economy.construct_industry(
		state,
		"usa",
		"iron_mine",
		"government",
		"request_1",
		"region_usa_california"
	):
		failures.append("Duplicate construction request was accepted.")
	if state.economic_state != after_first:
		failures.append("Duplicate construction changed state.")

	var before_invalid: Dictionary = state.economic_state.duplicate(true)
	if economy.construct_industry(
		state,
		"usa",
		"missing_industry",
		"government",
		"request_2"
	):
		failures.append("Invalid construction request was accepted.")
	if state.economic_state != before_invalid:
		failures.append("Invalid construction changed state.")

	record["treasury"] = 0
	record = state.economic_state["usa"]
	record["treasury"] = 0
	var before_insufficient: Dictionary = state.economic_state.duplicate(true)
	if economy.construct_industry(
		state,
		"usa",
		"iron_mine",
		"government",
		"request_3"
	):
		failures.append("Insufficient construction request was accepted.")
	if state.economic_state != before_insufficient:
		failures.append("Insufficient construction changed state.")


func _test_timing_and_speeds(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var state: GameState = setup["state"] as GameState
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	if not economy.advance(state, 86400 * 3):
		failures.append("Large economic time advance failed.")
	var schedule: Dictionary = state.economic_state["usa"]["tick_schedule"]
	if schedule["production_accumulator_seconds"] != 0:
		failures.append("Production schedule did not normalize.")
	if schedule["market_accumulator_seconds"] != 0:
		failures.append("Market schedule did not normalize.")
	if schedule["finance_accumulator_seconds"] != 0:
		failures.append("Finance schedule did not normalize.")

	var bulk_setup: Dictionary = _create_setup(failures)
	var stepped_setup: Dictionary = _create_setup(failures)
	var bulk_state: GameState = bulk_setup["state"] as GameState
	var stepped_state: GameState = stepped_setup["state"] as GameState
	var bulk_economy: EconomySimulation = (
		bulk_setup["economy"] as EconomySimulation
	)
	var stepped_economy: EconomySimulation = (
		stepped_setup["economy"] as EconomySimulation
	)
	if not bulk_economy.advance(bulk_state, 86400):
		failures.append("Bulk 24-hour economic advance failed.")
	for hour in range(24):
		if not stepped_economy.advance(stepped_state, 3600):
			failures.append("One-hour economic advance failed.")
	if bulk_state.economic_state != stepped_state.economic_state:
		failures.append("24-hour bulk and stepped advances differed.")

	var manager_one: GameManager = GameManager.new()
	manager_one.start_new_game("usa")
	manager_one.set_speed_multiplier(1)
	manager_one._process(60.0)
	var economy_one: Dictionary = manager_one.get_game_state().economic_state.duplicate(
		true
	)

	var manager_eight: GameManager = GameManager.new()
	manager_eight.start_new_game("usa")
	manager_eight.set_speed_multiplier(8)
	manager_eight._process(450.0 / 60.0)
	var economy_eight: Dictionary = manager_eight.get_game_state().economic_state.duplicate(
		true
	)
	if economy_one != economy_eight:
		failures.append("Equivalent simulated time differed by speed.")

	manager_one.set_paused(true)
	var paused_snapshot: Dictionary = manager_one.get_game_state().economic_state.duplicate(
		true
	)
	manager_one._process(60.0)
	if manager_one.get_game_state().economic_state != paused_snapshot:
		failures.append("Paused game advanced economic state.")
	manager_one.free()
	manager_eight.free()


func _test_save_load(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var state: GameState = setup["state"] as GameState
	var economy: EconomySimulation = setup["economy"] as EconomySimulation

	var save_system: SaveSystem = SaveSystem.new(
		"user://economic_simulation_test_saves"
	)
	save_system.create_save_directory()
	save_system.delete_save(1)
	save_system.delete_save(2)
	save_system.delete_save(3)

	var before_update_state: Dictionary = state.economic_state.duplicate(true)
	if not save_system.save_game(1, state):
		failures.append("Pre-update version-3 economic save failed.")
	else:
		var load_result: Dictionary = save_system.load_game(
			1,
			economy.get_data_definitions()
		)
		if not load_result.get("ok", false):
			failures.append("Pre-update version-3 economic load failed.")
		else:
			var loaded_state: GameState = load_result["state"] as GameState
			if loaded_state.economic_state != before_update_state:
				failures.append("Pre-update economic state was not preserved.")

	economy.advance(state, 3600)
	if not save_system.save_game(1, state):
		failures.append("Post-update version-3 economic save failed.")
	else:
		var post_update_load: Dictionary = save_system.load_game(
			1,
			economy.get_data_definitions()
		)
		if not post_update_load.get("ok", false):
			failures.append("Post-update version-3 economic load failed.")
		else:
			var loaded_state: GameState = post_update_load["state"] as GameState
			if loaded_state.economic_state != state.economic_state:
				failures.append("Post-update economic state was not preserved.")

	var version_one_data: Dictionary = state.to_dictionary()
	version_one_data.erase("selected_country_id")
	_write_text(
		save_system.get_save_path(2),
		JSON.stringify({
			"format_version": 1,
			"saved_at": "2025-01-01",
			"game_state": version_one_data,
		})
	)
	var version_one_result: Dictionary = save_system.load_game(
		2,
		economy.get_data_definitions()
	)
	if not version_one_result.get("ok", false):
		failures.append("Version-1 economic save could not load.")

	var legacy_version_one_data: Dictionary = state.to_dictionary()
	legacy_version_one_data.erase("selected_country_id")
	legacy_version_one_data["economic_state"] = {
		"usa": {"population": 340000000, "treasury": 123456},
		"gbr": {"population": 69000000, "treasury": 50000},
		"fra": {"population": 68000000, "treasury": 50000},
	}
	_write_text(
		save_system.get_save_path(2),
		JSON.stringify({
			"format_version": 1,
			"saved_at": "2025-01-01",
			"game_state": legacy_version_one_data,
		})
	)
	var legacy_version_one_result: Dictionary = save_system.load_game(
		2,
		economy.get_data_definitions()
	)
	if not legacy_version_one_result.get("ok", false):
		failures.append("Legacy version-1 save could not migrate.")
	else:
		var legacy_state: GameState = (
			legacy_version_one_result["state"] as GameState
		)
		if legacy_state.economic_state["usa"]["treasury"] != 123456:
			failures.append("Legacy version-1 treasury was not preserved.")
		if legacy_state.economic_state["usa"]["inventories"]["iron_ore"] != 5000000:
			failures.append("Legacy version-1 economy was not initialized.")

	_write_text(
		save_system.get_save_path(3),
		JSON.stringify({
			"format_version": 2,
			"saved_at": "2025-01-01",
			"game_state": state.to_dictionary(),
		})
	)
	var version_two_result: Dictionary = save_system.load_game(
		3,
		economy.get_data_definitions()
	)
	if not version_two_result.get("ok", false):
		failures.append("Version-2 economic save could not load.")

	var legacy_version_two_data: Dictionary = state.to_dictionary()
	legacy_version_two_data["economic_state"] = {
		"usa": {"population": 340000000, "treasury": 654321},
		"gbr": {"population": 69000000, "treasury": 50000},
		"fra": {"population": 68000000, "treasury": 50000},
	}
	_write_text(
		save_system.get_save_path(3),
		JSON.stringify({
			"format_version": 2,
			"saved_at": "2025-01-01",
			"game_state": legacy_version_two_data,
		})
	)
	var legacy_version_two_result: Dictionary = save_system.load_game(
		3,
		economy.get_data_definitions()
	)
	if not legacy_version_two_result.get("ok", false):
		failures.append("Legacy version-2 save could not migrate.")
	else:
		var legacy_state: GameState = (
			legacy_version_two_result["state"] as GameState
		)
		if legacy_state.economic_state["usa"]["treasury"] != 654321:
			failures.append("Legacy version-2 treasury was not preserved.")
		if legacy_state.economic_state["usa"]["markets"]["iron_ore"]["current_price_milli"] != 1200:
			failures.append("Legacy version-2 economy was not initialized.")

	var malformed_data: Dictionary = state.to_dictionary()
	malformed_data["economic_state"]["usa"]["inventories"]["iron_ore"] = -1
	_write_text(
		save_system.get_save_path(1),
		JSON.stringify({
			"format_version": SaveSystem.CURRENT_FORMAT_VERSION,
			"saved_at": "2025-01-01",
			"game_state": malformed_data,
		})
	)
	if save_system.load_game(1, economy.get_data_definitions()).get("ok", false):
		failures.append("Malformed economic save was accepted.")

	var missing_good_data: Dictionary = state.to_dictionary()
	missing_good_data["economic_state"]["usa"]["inventories"].erase(
		"iron_ore"
	)
	var active_snapshot: Dictionary = state.to_dictionary()
	if state.from_dictionary(
		missing_good_data,
		SaveSystem.CURRENT_FORMAT_VERSION,
		economy.get_data_definitions()
	):
		failures.append("Economic state missing a good was accepted.")
	if state.to_dictionary() != active_snapshot:
		failures.append("Invalid economic state partially replaced active state.")

	_write_text(
		save_system.get_save_path(1),
		JSON.stringify({
			"format_version": SaveSystem.CURRENT_FORMAT_VERSION,
			"saved_at": "2025-01-01",
			"game_state": missing_good_data,
		})
	)
	var slot_info: Dictionary = save_system.get_slot_info(
		1,
		economy.get_data_definitions()
	)
	if slot_info["valid"]:
		failures.append("Slot info accepted an incomplete economic record.")

	var manager: GameManager = GameManager.new()
	manager.save_system = SaveSystem.new(
		"user://economic_manager_test_saves"
	)
	manager.save_system.create_save_directory()
	manager.save_system.delete_save(1)
	manager.start_new_game("usa")
	var active_economic_state: Dictionary = (
		manager.get_game_state().economic_state.duplicate(true)
	)
	_write_text(manager.save_system.get_save_path(1), "{invalid json")
	if manager.load_game(1):
		failures.append("Invalid economic save replaced active game state.")
	if manager.get_game_state().economic_state != active_economic_state:
		failures.append("Invalid economic save partially replaced active state.")
	manager.save_system.delete_save(1)
	manager.free()

	save_system.delete_save(1)
	save_system.delete_save(2)
	save_system.delete_save(3)


func _test_benchmark(failures: Array[String]) -> void:
	var setup: Dictionary = _create_setup(failures)
	var state: GameState = setup["state"] as GameState
	var economy: EconomySimulation = setup["economy"] as EconomySimulation
	for industry_count in [100, 500, 1000]:
		_create_synthetic_industries(
			state,
			economy,
			industry_count
		)
		var memory_before: int = int(
			Performance.get_monitor(Performance.MEMORY_STATIC)
		)
		var start_time: int = Time.get_ticks_usec()
		if not economy.advance(state, 3600):
			failures.append("Synthetic economic benchmark failed.")
		var elapsed_usec: int = Time.get_ticks_usec() - start_time
		var memory_after: int = int(
			Performance.get_monitor(Performance.MEMORY_STATIC)
		)
		print(
			"Economy benchmark: %d industries; tick=%d us; static memory=%d bytes" % [
				industry_count,
				elapsed_usec,
				memory_after - memory_before,
			]
		)


func _create_setup(failures: Array[String]) -> Dictionary:
	var state: GameState = GameState.new()
	var world: WorldSimulation = WorldSimulation.new("res://data")
	if not world.initialize_new_game(state, "usa"):
		failures.append("Economic test world initialization failed.")
	var economy: EconomySimulation = EconomySimulation.new("res://data")
	if not economy.initialize_new_game(state, world):
		failures.append("Economic test economy initialization failed.")
	return {
		"state": state,
		"world": world,
		"economy": economy,
	}


func _set_industries(
	state: GameState,
	economy: EconomySimulation,
	industry_definitions: Array,
	inventories: Dictionary,
	available_workforce: int
) -> void:
	var record: Dictionary = state.economic_state["usa"]
	var zero_goods: Dictionary = _create_zero_goods_map(
		economy.economy_data.get_goods()
	)
	record["inventories"] = zero_goods.duplicate(true)
	for good_id in inventories.keys():
		record["inventories"][good_id] = int(inventories[good_id])
	record["storage_limits"] = _create_storage_limits_map(
		economy.economy_data.get_goods()
	)
	record["production_rates"] = zero_goods.duplicate(true)
	record["consumption_rates"] = zero_goods.duplicate(true)
	record["shortages"] = zero_goods.duplicate(true)
	record["surpluses"] = zero_goods.duplicate(true)
	record["available_workforce"] = available_workforce
	record["employed_workforce"] = 0
	record["unemployment"] = available_workforce
	record["tick_schedule"] = {
		"production_accumulator_seconds": 0,
		"market_accumulator_seconds": 0,
		"finance_accumulator_seconds": 0,
	}

	var industries: Dictionary = {}
	for industry_definition in industry_definitions:
		var industry_id: String = industry_definition["id"]
		var industry_type: Dictionary = economy.economy_data.get_industry_type(
			industry_definition["type_id"]
		)
		industries[industry_id] = {
			"id": industry_id,
			"type_id": industry_definition["type_id"],
			"country_id": "usa",
			"region_id": "",
			"capacity_milli": int(industry_definition["capacity_milli"]),
			"efficiency_milli": int(industry_definition["efficiency_milli"]),
			"workforce_required": int(industry_type["workforce_required"]),
			"ownership": industry_definition["ownership"],
			"operating_status": "operating",
			"allocated_workforce": 0,
			"production_rate_milli": 0,
			"consumption_rates": zero_goods.duplicate(true),
		}
	record["industries"] = industries


func _create_synthetic_industries(
	state: GameState,
	economy: EconomySimulation,
	industry_count: int
) -> void:
	var record: Dictionary = state.economic_state["usa"]
	var zero_goods: Dictionary = _create_zero_goods_map(
		economy.economy_data.get_goods()
	)
	record["inventories"] = zero_goods.duplicate(true)
	record["storage_limits"] = _create_storage_limits_map(
		economy.economy_data.get_goods()
	)
	record["production_rates"] = zero_goods.duplicate(true)
	record["consumption_rates"] = zero_goods.duplicate(true)
	record["shortages"] = zero_goods.duplicate(true)
	record["surpluses"] = zero_goods.duplicate(true)
	record["available_workforce"] = industry_count * 100
	record["employed_workforce"] = 0
	record["unemployment"] = industry_count * 100
	record["tick_schedule"] = {
		"production_accumulator_seconds": 0,
		"market_accumulator_seconds": 0,
		"finance_accumulator_seconds": 0,
	}

	var industries: Dictionary = {}
	for index in range(industry_count):
		var industry_id: String = "industry_usa_iron_mine_%04d" % index
		industries[industry_id] = {
			"id": industry_id,
			"type_id": "iron_mine",
			"country_id": "usa",
			"region_id": "",
			"capacity_milli": 1000,
			"efficiency_milli": 1000,
			"workforce_required": 100,
			"ownership": "private",
			"operating_status": "operating",
			"allocated_workforce": 0,
			"production_rate_milli": 0,
			"consumption_rates": zero_goods.duplicate(true),
		}
	record["industries"] = industries


func _create_zero_goods_map(goods: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for good_id in goods.keys():
		result[String(good_id)] = 0
	return result


func _create_storage_limits_map(goods: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for good_id in goods.keys():
		result[String(good_id)] = int(goods[good_id]["storage_capacity_milli"])
	return result


func _multiply_div(value: int, numerator: int, denominator: int) -> int:
	if denominator <= 0:
		return 0
	return int(float(value) * float(numerator) / float(denominator))


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Test could not write: " + path)
		return
	file.store_string(text)
	file.close()
