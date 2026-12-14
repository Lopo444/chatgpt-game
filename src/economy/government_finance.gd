class_name GovernmentFinance
extends RefCounted

const SCALE: int = 1000
const POPULATION_DIVISOR: int = 1000000


func process_day(
	economic_record: Dictionary,
	economy_data: EconomyData
) -> void:
	var government: Dictionary = economic_record["government"]
	var population: int = int(economic_record["population"])
	var tax_revenue_milli: int = _multiply_div(
		population,
		int(government["tax_rate_milli"]),
		POPULATION_DIVISOR
	)
	var government_spending_milli: int = _multiply_div(
		population,
		int(government["spending_level_milli"]),
		POPULATION_DIVISOR
	)

	var total_operating_cost_milli: int = 0
	var government_operating_cost_milli: int = 0
	for industry_id in economic_record["industries"].keys():
		var industry: Dictionary = economic_record["industries"][industry_id]
		var industry_type: Dictionary = economy_data.get_industry_type(
			industry["type_id"]
		)
		var operating_cost_milli: int = int(
			industry_type["operating_cost_milli"]
		)
		total_operating_cost_milli += operating_cost_milli
		if industry["ownership"] == "government":
			government_operating_cost_milli += operating_cost_milli

	var industrial_subsidies_milli: int = _multiply_div(
		total_operating_cost_milli,
		int(government["subsidy_level_milli"]),
		SCALE
	)
	var mandatory_obligations_milli: int = (
		industrial_subsidies_milli
		+ government_operating_cost_milli
	)
	var available_funds_milli: int = (
		int(economic_record["treasury"])
		+ tax_revenue_milli
	)
	var mandatory_paid_milli: int = mini(
		available_funds_milli,
		mandatory_obligations_milli
	)
	var remaining_funds_milli: int = (
		available_funds_milli - mandatory_paid_milli
	)
	var discretionary_paid_milli: int = 0
	var unmet_discretionary_milli: int = 0
	if remaining_funds_milli >= government_spending_milli:
		discretionary_paid_milli = government_spending_milli
	else:
		unmet_discretionary_milli = government_spending_milli

	var unmet_mandatory_milli: int = (
		mandatory_obligations_milli - mandatory_paid_milli
	)
	var budget_balance_milli: int = (
		tax_revenue_milli
		- mandatory_paid_milli
		- discretionary_paid_milli
	)

	government["tax_revenue_milli"] = tax_revenue_milli
	government["government_spending_milli"] = government_spending_milli
	government["industrial_subsidies_milli"] = industrial_subsidies_milli
	government[
		"government_operating_costs_milli"
	] = government_operating_cost_milli
	government["government_spending_paid_milli"] = discretionary_paid_milli
	government["mandatory_obligations_milli"] = mandatory_obligations_milli
	government["mandatory_obligations_paid_milli"] = mandatory_paid_milli
	government[
		"unmet_mandatory_obligations_milli"
	] = unmet_mandatory_milli
	government[
		"unmet_discretionary_obligations_milli"
	] = unmet_discretionary_milli
	government["unmet_obligations_milli"] = (
		unmet_mandatory_milli + unmet_discretionary_milli
	)
	government["budget_balance_milli"] = budget_balance_milli
	economic_record["treasury"] = maxi(
		0,
		remaining_funds_milli - discretionary_paid_milli
	)


static func _multiply_div(value: int, numerator: int, denominator: int) -> int:
	if denominator <= 0:
		return 0
	return int(float(value) * float(numerator) / float(denominator))
