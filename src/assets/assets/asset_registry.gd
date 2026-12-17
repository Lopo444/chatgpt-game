extends RefCounted
class_name AssetRegistry

var manifest: Dictionary = {}
var by_id: Dictionary = {}

func load_manifest(path: String = "res://data/assets/asset_manifest.json") -> PackedStringArray:
    var errors := PackedStringArray()
    by_id.clear()
    if not FileAccess.file_exists(path):
        errors.append("Asset manifest missing: %s" % path)
        return errors
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not (parsed is Dictionary):
        errors.append("Asset manifest is not a JSON object")
        return errors
    manifest = parsed
    for group_name in ["units", "structures"]:
        var group: Variant = manifest.get(group_name, [])
        if not (group is Array):
            errors.append("Asset group is not an array: %s" % group_name)
            continue
        for record in group:
            if not (record is Dictionary):
                errors.append("Malformed asset record")
                continue
            var asset_id := str(record.get("id", ""))
            if asset_id.is_empty():
                errors.append("Asset record missing id in group %s" % group_name)
            elif not record.get("scene") is String or not record.scene.begins_with("res://") or not record.get("required_sockets") is Array:
                errors.append("Invalid visual contract: "+asset_id)
            elif by_id.has(asset_id):
                errors.append("Duplicate asset id: %s" % asset_id)
            else:
                by_id[asset_id] = record
    return errors

func local_scene(key: String) -> PackedScene:
    if OS.get_environment("FIELD_PORTABLE") == "1" or not key.is_valid_identifier():
        return null
    var path := "res://assets/local_detail/" + key
    if not ResourceLoader.exists(path + ".glb"):
        return null
    var wrapper := path + ".tscn"
    if ResourceLoader.exists(wrapper):
        return load(wrapper) as PackedScene
    return load(path + ".glb") as PackedScene

func resolve_scene(asset_id: String, variant: int = 0) -> PackedScene:
    var record: Dictionary = by_id.get(asset_id, {})
    var options: Array = record.get("local_variants",[])
    if not options.is_empty():
        var detail := local_scene(options[posmod(variant,options.size())])
        if detail and valid_sockets(detail,record):
            return detail
    var path := str(record.get("scene", ""))
    if path.is_empty() or not ResourceLoader.exists(path):
        return null
    return load(path) as PackedScene

func record(asset_id: String) -> Dictionary:
    return by_id.get(asset_id, {}).duplicate(true)

func valid_sockets(scene: PackedScene, asset: Dictionary) -> bool:
    var visual := scene.instantiate()
    if visual == null:
        return false
    var valid := visual is Node3D and not visual is CollisionObject3D
    if not visual.find_children("*","CollisionObject3D",true,false).is_empty():
        push_error("Visual scene owns physics bodies: "+asset.id)
        valid = false
    for socket in asset.required_sockets:
        if not socket is String or not socket.is_valid_identifier() or visual.find_children(socket,"Node3D",true,false).size()!=1:
            push_error("Missing socket %s on %s" % [socket, asset.id])
            valid = false
    visual.free()
    return valid
