extends RefCounted

const PATHS := {
	"infantry": "res://data/units/infantry/rifle_squad.json",
	"vehicle": "res://data/units/vehicles/main_battle_tank.json"
}
var units := {}
var wave := {}
var registry := AssetRegistry.new()

func initialize() -> bool:
	var loader := DefinitionLoader.new()
	var errors := registry.load_manifest()
	if not errors.is_empty():
		push_error(str(errors))
		return false
	var pending := {}
	for kind in PATHS:
		var unit := loader.load_json(PATHS[kind], ["id", "category", "model_scene", "weapon_ids"])
		if unit.get("category") != kind or unit.get("schema_version") != 1:
			return false
		if not positive(unit, ["max_health", "movement_speed", "navigation_clearance"]):
			return false
		if not unit.weapon_ids is Array or unit.weapon_ids.size() != 1:
			return false
		var id := str(unit.weapon_ids[0])
		if id.is_empty() or not id.is_valid_identifier():
			return false
		var weapon := loader.load_json("res://data/weapons/%s.json" % id)
		if weapon.get("id") != id or weapon.get("schema_version") != 1:
			return false
		if not positive(weapon, ["range", "damage", "cooldown", "base_accuracy"]) or weapon.base_accuracy > 1:
			return false
		var asset := registry.record(unit.id)
		if asset.get("scene") != unit.model_scene or asset.get("category") != kind:
			return false
		unit.weapon = weapon
		unit.visual = registry.resolve_scene(unit.id)
		if unit.visual == null:
			if ResourceLoader.exists(unit.model_scene) or asset.get("status") not in ["placeholder_expected", "external_asset_expected"]:
				return false
		elif not registry.valid_sockets(unit.visual, asset):
			return false
		unit.variants = []
		for i in range(1,asset.get("local_variants",[]).size()):
			var variant := registry.resolve_scene(unit.id,i)
			if variant and variant != unit.visual:
				unit.variants.append(variant)
		pending[kind] = unit
	# Campaign stock and tactical counters must resolve to the same definition.
	var supply = preload("res://src/military/mobilization.gd").definitions
	for spec in GameState.Forces.templates.values():
		for item in spec.equipment:
			var category: String = registry.record(item).get("category","")
			if pending.get(category,{}).get("id")!=item or not supply.reserve.has(item) or not supply.programs.has(item):
				return false
	var config := loader.load_json("res://data/tactical/reinforcements.json", ["mixed_wave"])
	if not config.get("mixed_wave") is Dictionary:
		return false
	if not positive(config.mixed_wave, ["cost", "cooldown", "infantry", "vehicles"]):
		return false
	for key in ["infantry", "vehicles"]:
		if config.mixed_wave[key] != floorf(config.mixed_wave[key]):
			return false
	wave = config.mixed_wave
	units = pending
	return true

static func positive(record: Dictionary, keys: Array) -> bool:
	for key in keys:
		var value: Variant = record.get(key)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value <= 0:
			return false
	return true
