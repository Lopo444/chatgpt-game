extends RefCounted
class_name BattlefieldMetadata

var region_id := "sandbox"
var display_name := "Procedural Sector"
var climate := "temperate"
var urbanization := 0.45
var forest_cover := 0.40
var water_probability := 0.35
var elevation_scale := 8.0
var road_density := 1.0
var settlement_density := 1.0
var strategic_tags: Array[String] = []
var latitude := 0.0
var longitude := 0.0

static func load_file(path: String) -> BattlefieldMetadata:
    var result := BattlefieldMetadata.new()
    if not FileAccess.file_exists(path):
        return result
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not (parsed is Dictionary):
        return result
    result.region_id = str(parsed.get("region_id", result.region_id))
    result.display_name = str(parsed.get("display_name", result.display_name))
    result.climate = str(parsed.get("climate", result.climate))
    result.urbanization = clampf(float(parsed.get("urbanization", result.urbanization)), 0.0, 1.0)
    result.forest_cover = clampf(float(parsed.get("forest_cover", result.forest_cover)), 0.0, 1.0)
    result.water_probability = clampf(float(parsed.get("water_probability", result.water_probability)), 0.0, 1.0)
    result.elevation_scale = clampf(float(parsed.get("elevation_scale", result.elevation_scale)), 0.0, 30.0)
    result.road_density = clampf(float(parsed.get("road_density", result.road_density)), 0.2, 3.0)
    result.settlement_density = clampf(float(parsed.get("settlement_density", result.settlement_density)), 0.2, 3.0)
    result.latitude = float(parsed.get("latitude", result.latitude))
    result.longitude = float(parsed.get("longitude", result.longitude))
    var tags: Variant = parsed.get("strategic_tags", [])
    if tags is Array:
        for tag in tags:
            result.strategic_tags.append(str(tag))
    return result
