extends RefCounted
class_name BattlefieldGenerationReport

var seed := 0
var size_name := "medium"
var biome := "temperate"
var region_id := "sandbox"
var counts: Dictionary = {}
var warnings: Array[String] = []
var elapsed_ms := 0

func increment(key: String, amount: int = 1) -> void:
    counts[key] = int(counts.get(key, 0)) + amount

func validate(half_extent: float, obstacles: Array, objectives: Array[Vector3], bridges: Array[Dictionary]) -> void:
    if obstacles.is_empty(): warnings.append("No navigation obstacles were generated.")
    if objectives.size() < 3: warnings.append("Fewer than three strategic objectives were generated.")
    for objective in objectives:
        if absf(objective.x) > half_extent or absf(objective.z) > half_extent:
            warnings.append("Objective outside battlefield bounds: %s" % objective)
    if int(counts.get("rivers", 0)) > 0 and bridges.is_empty(): warnings.append("River generated without a bridge crossing.")
    if int(counts.get("roads", 0)) < 2: warnings.append("Sparse road network may limit tactical mobility.")

func to_dictionary() -> Dictionary:
    return {"seed": seed, "size": size_name, "biome": biome, "region_id": region_id, "counts": counts, "warnings": warnings, "elapsed_ms": elapsed_ms}

func save_to(path: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file != null:
        file.store_string(JSON.stringify(to_dictionary(), "  "))
