extends RefCounted
class_name DefinitionLoader

var cache: Dictionary = {}

func load_json(path: String, required_fields: Array[String] = []) -> Dictionary:
    if cache.has(path):
        return cache[path].duplicate(true)
    if not FileAccess.file_exists(path):
        push_error("Definition missing: %s" % path)
        return {}
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not (parsed is Dictionary):
        push_error("Definition is not an object: %s" % path)
        return {}
    for field in required_fields:
        if not parsed.has(field):
            push_error("Definition %s missing field %s" % [path, field])
            return {}
    cache[path] = parsed
    return parsed.duplicate(true)

func clear_cache() -> void:
    cache.clear()
