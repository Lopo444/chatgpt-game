extends RefCounted
class_name FeatureFlags
var values: Dictionary = {}
func load_from(path: String = "res://data/config/feature_flags.json") -> bool:
    if not FileAccess.file_exists(path): return false
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not (parsed is Dictionary): return false
    values = parsed
    return true
func enabled(flag: String, fallback := false) -> bool:
    return bool(values.get(flag, fallback))
