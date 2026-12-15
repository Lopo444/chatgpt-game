extends RefCounted
class_name TacticalBattleRequest
const SCHEMA_VERSION := 1
var battle_id := ""
var region_id := ""
var seed := 0
var map_size := "medium"
var attacker_units: Array = []
var defender_units: Array = []
var strategic_modifiers: Dictionary = {}
func validate() -> PackedStringArray:
    var errors := PackedStringArray()
    if battle_id.is_empty(): errors.append("battle_id is required")
    if region_id.is_empty(): errors.append("region_id is required")
    if map_size not in ["small","medium","large","huge"]: errors.append("invalid map_size")
    return errors
func to_dictionary() -> Dictionary:
    return {"schema_version":SCHEMA_VERSION,"battle_id":battle_id,"region_id":region_id,"seed":seed,"map_size":map_size,"attacker_units":attacker_units,"defender_units":defender_units,"strategic_modifiers":strategic_modifiers}
