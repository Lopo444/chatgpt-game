extends RefCounted
class_name TacticalBattleResult
const SCHEMA_VERSION := 1
var battle_id := ""
var winner := "aborted"
var duration_seconds := 0.0
var attacker_losses: Array = []
var defender_losses: Array = []
var equipment_captured: Array = []
var territory_result: Dictionary = {}
func to_dictionary() -> Dictionary:
    return {"schema_version":SCHEMA_VERSION,"battle_id":battle_id,"winner":winner,"duration_seconds":duration_seconds,"attacker_losses":attacker_losses,"defender_losses":defender_losses,"equipment_captured":equipment_captured,"territory_result":territory_result}
