extends RefCounted
class_name SaveMigrationRegistry
const CURRENT_VERSION := 1
func migrate(data: Dictionary) -> Dictionary:
    var version := int(data.get("save_version",0))
    if version == 0: data = _v0_to_v1(data); version = 1
    if version != CURRENT_VERSION: push_error("Unsupported save version: %d" % version)
    return data
func _v0_to_v1(data: Dictionary) -> Dictionary:
    data["save_version"] = 1
    if not data.has("active_battles"): data["active_battles"] = []
    return data
