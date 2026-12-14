class_name ProductionSystem
extends RefCounted

const SCALE: int = 1000


func process_hour(
	economic_record: Dictionary,
	economy_data: EconomyData
) -> void:
	var industries: Dictionary = economic_record["industries"]
	var inventories: Dictionary = economic_record["inventories"]
	var storage_limits: Dictionary = economic_record["storage_limits"]
	var goods: Dictionary = economy_data.get_goods()
	var industry_ids: Array = industries.keys()
	industry_ids.sort()

	var total_workforce_required: int = 0
	for industry_id in industry_ids:
		var industry: Dictionary = industries[industry_id]
		total_workforce_required += int(industry["workforce_required"])

	var available_workforce: int = int(
		economic_record["available_workforce"]
	)
	var labor_factor_milli: int = 1000
	if total_workforce_required > 0:
		labor_factor_milli = mini(
			SCALE,
			_multiply_div(
				available_workforce,
				SCALE,
				total_workforce_required
			)
		)

	var desired_scales: Dictionary = {}
	var pre_scales: Dictionary = {}
	var desired_outputs: Dictionary = _create_zero_goods_map(goods)
	var desired_inputs: Dictionary = _create_zero_goods_map(goods)

	for industry_id in industry_ids:
		var industry: Dictionary = industries[industry_id]
		var industry_type: Dictionary = economy_data.get_industry_type(
			industry["type_id"]
		)
		var desired_scale_milli: int = _multiply_div(
			int(industry["capacity_milli"]),
			int(industry["efficiency_milli"]),
			SCALE
		)
		var allocated_workforce: int = _multiply_div(
			int(industry["workforce_required"]),
			labor_factor_milli,
			SCALE
		)
		var pre_scale_milli: int = mini(
			desired_scale_milli,
			labor_factor_milli
		)

		industry["allocated_workforce"] = allocated_workforce
		desired_scales[industry_id] = desired_scale_milli
		pre_scales[industry_id] = pre_scale_milli

		for output in industry_type["outputs"]:
			var good_id: String = output["good_id"]
			var quantity_milli: int = _multiply_div(
				int(output["quantity_milli"]),
				pre_scale_milli,
				SCALE
			)
			desired_outputs[good_id] += quantity_milli

		for input in industry_type["inputs"]:
			var good_id: String = input["good_id"]
			var quantity_milli: int = _multiply_div(
				int(input["quantity_milli"]),
				pre_scale_milli,
				SCALE
			)
			desired_inputs[good_id] += quantity_milli

	var output_storage_factors: Dictionary = {}
	for good_id in goods.keys():
		var good_id_string: String = String(good_id)
		var desired_output: int = int(desired_outputs[good_id_string])
		var storage_limit: int = int(storage_limits[good_id_string])
		if desired_output == 0:
			output_storage_factors[good_id_string] = SCALE
			continue
		if storage_limit == 0:
			output_storage_factors[good_id_string] = 0
			continue
		var available_storage: int = maxi(
			0,
			storage_limit - int(inventories[good_id_string])
		)
		output_storage_factors[good_id_string] = mini(
			SCALE,
			_multiply_div(available_storage, SCALE, desired_output)
		)

	for industry_id in industry_ids:
		var industry: Dictionary = industries[industry_id]
		var industry_type: Dictionary = economy_data.get_industry_type(
			industry["type_id"]
		)
		var storage_factor_milli: int = SCALE
		for output in industry_type["outputs"]:
			storage_factor_milli = mini(
				storage_factor_milli,
				int(output_storage_factors[output["good_id"]])
			)
		pre_scales[industry_id] = mini(
			int(pre_scales[industry_id]),
			storage_factor_milli
		)

	desired_inputs = _create_zero_goods_map(goods)
	for industry_id in industry_ids:
		var industry: Dictionary = industries[industry_id]
		var industry_type: Dictionary = economy_data.get_industry_type(
			industry["type_id"]
		)
		var pre_scale_milli: int = int(pre_scales[industry_id])
		for input in industry_type["inputs"]:
			var good_id: String = input["good_id"]
			var quantity_milli: int = _multiply_div(
				int(input["quantity_milli"]),
				pre_scale_milli,
				SCALE
			)
			desired_inputs[good_id] += quantity_milli

	var input_allocation_factors: Dictionary = {}
	for good_id in goods.keys():
		var good_id_string: String = String(good_id)
		var desired_input: int = int(desired_inputs[good_id_string])
		if desired_input == 0:
			input_allocation_factors[good_id_string] = SCALE
			continue
		input_allocation_factors[good_id_string] = mini(
			SCALE,
			_multiply_div(
				int(inventories[good_id_string]),
				SCALE,
				desired_input
			)
		)

	var consumption_by_good: Dictionary = _create_zero_goods_map(goods)
	var output_by_good: Dictionary = _create_zero_goods_map(goods)
	var inventory_before: Dictionary = inventories.duplicate(true)
	var employed_workforce: int = 0

	for industry_id in industry_ids:
		var industry: Dictionary = industries[industry_id]
		var industry_type: Dictionary = economy_data.get_industry_type(
			industry["type_id"]
		)
		var final_scale_milli: int = int(pre_scales[industry_id])

		for input in industry_type["inputs"]:
			final_scale_milli = mini(
				final_scale_milli,
				int(input_allocation_factors[input["good_id"]])
			)

		industry["allocated_workforce"] = _multiply_div(
			int(industry["workforce_required"]),
			labor_factor_milli,
			SCALE
		)
		employed_workforce += int(industry["allocated_workforce"])

		var industry_consumption: Dictionary = _create_zero_goods_map(goods)
		for input in industry_type["inputs"]:
			var good_id: String = input["good_id"]
			var quantity_milli: int = _multiply_div(
				int(input["quantity_milli"]),
				final_scale_milli,
				SCALE
			)
			industry_consumption[good_id] = quantity_milli
			consumption_by_good[good_id] += quantity_milli

		var industry_production: int = 0
		for output in industry_type["outputs"]:
			var good_id: String = output["good_id"]
			var quantity_milli: int = _multiply_div(
				int(output["quantity_milli"]),
				final_scale_milli,
				SCALE
			)
			output_by_good[good_id] += quantity_milli
			industry_production += quantity_milli

		industry["consumption_rates"] = industry_consumption
		industry["production_rate_milli"] = industry_production
		if final_scale_milli == 0:
			industry["operating_status"] = "idle"
		elif final_scale_milli < int(desired_scales[industry_id]):
			industry["operating_status"] = "limited"
		else:
			industry["operating_status"] = "operating"

	for good_id in goods.keys():
		var good_id_string: String = String(good_id)
		inventories[good_id_string] -= int(
			consumption_by_good[good_id_string]
		)
		inventories[good_id_string] += int(output_by_good[good_id_string])
		inventories[good_id_string] = maxi(0, int(inventories[good_id_string]))

	economic_record["production_rates"] = output_by_good
	economic_record["consumption_rates"] = consumption_by_good
	economic_record["employed_workforce"] = employed_workforce
	economic_record["unemployment"] = maxi(
		0,
		available_workforce - employed_workforce
	)

	var shortages: Dictionary = _create_zero_goods_map(goods)
	var surpluses: Dictionary = _create_zero_goods_map(goods)
	for good_id in goods.keys():
		var good_id_string: String = String(good_id)
		var desired_input: int = int(desired_inputs[good_id_string])
		var available_input: int = int(inventory_before[good_id_string])
		shortages[good_id_string] = maxi(
			0,
			desired_input - available_input
		)
		surpluses[good_id_string] = maxi(
			0,
			int(output_by_good[good_id_string])
			- int(consumption_by_good[good_id_string])
		)
	economic_record["shortages"] = shortages
	economic_record["surpluses"] = surpluses


static func _create_zero_goods_map(goods: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for good_id in goods.keys():
		result[String(good_id)] = 0
	return result


static func _multiply_div(value: int, numerator: int, denominator: int) -> int:
	if denominator <= 0:
		return 0
	return int(float(value) * float(numerator) / float(denominator))
