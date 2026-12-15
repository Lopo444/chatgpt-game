extends RefCounted
class_name SaveManager
const CURRENT_VERSION := 1
var migrations := SaveMigrationRegistry.new()
func save_game(path: String, state: Dictionary) -> Error:
    var payload := state.duplicate(true)
    payload["save_version"] = CURRENT_VERSION
    payload["created_utc"] = Time.get_datetime_string_from_system(true)
    var file := FileAccess.open(path,FileAccess.WRITE)
    if file == null: return FileAccess.get_open_error()
    file.store_string(JSON.stringify(payload,"  "))
    return OK
func load_game(path: String) -> Dictionary:
    if not FileAccess.file_exists(path): return {}
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return migrations.migrate(parsed) if parsed is Dictionary else {}
