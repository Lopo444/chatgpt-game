class_name MarketSystem
extends RefCounted

const SCALE: int = 1000
const PRICE_DIVISOR: int = 1000000


func process_day(
	economic_record: Dictionary,
	economy_data: EconomyData
) -> void:
	var markets: Dictionary = economic_record["markets"]
	var production_rates: Dictionary = economic_record["production_rates"]
	var consumption_rates: Dictionary = economic_record["consumption_rates"]

	for good_id in economy_data.get_good_ids():
		var good: Dictionary = economy_data.get_good(good_id)
		var market: Dictionary = markets[good_id]
		var supply_milli: int = int(production_rates[good_id])
		var demand_milli: int = int(consumption_rates[good_id])
		var balance_milli: int = _calculate_balance(
			supply_milli,
			demand_milli
		)
		var current_price: int = int(market["current_price_milli"])
		var adjustment_milli: int = _multiply_div(
			current_price * balance_milli,
			int(good["market_sensitivity_milli"]),
			PRICE_DIVISOR
		)
		var reference_price: int = int(good["reference_price_milli"])
		var min_price: int = _multiply_div(
			reference_price,
			int(good["min_price_ratio_milli"]),
			SCALE
		)
		var max_price: int = _multiply_div(
			reference_price,
			int(good["max_price_ratio_milli"]),
			SCALE
		)
		var new_price: int = clampi(
			current_price + adjustment_milli,
			min_price,
			max_price
		)

		market["supply_milli"] = supply_milli
		market["demand_milli"] = demand_milli
		market["current_price_milli"] = new_price
		if demand_milli > supply_milli:
			market["status"] = "shortage"
		elif supply_milli > demand_milli:
			market["status"] = "surplus"
		else:
			market["status"] = "balanced"


static func _calculate_balance(supply_milli: int, demand_milli: int) -> int:
	var total_milli: int = supply_milli + demand_milli + 1
	return int(
		float(demand_milli - supply_milli)
		* float(SCALE)
		/ float(total_milli)
	)


static func _multiply_div(value: int, numerator: int, denominator: int) -> int:
	if denominator <= 0:
		return 0
	return int(float(value) * float(numerator) / float(denominator))
