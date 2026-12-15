extends RefCounted
## Lightweight tactical combat rules for the standalone RTS prototype.
## Static helper, no GameState mutations.

static func cover_factor(position: Vector3, blockers: Array, cover_radius: float = 5.0) -> float:
    var nearest := INF
    for item in blockers:
        var center: Vector3 = item["position"]
        var distance := Vector2(position.x - center.x, position.z - center.z).length() - float(item["radius"])
        nearest = minf(nearest, distance)
    return 0.65 if nearest < cover_radius else 1.0

static func accuracy(base_accuracy: float, suppression: float, moving: bool) -> float:
    var move_factor := 0.78 if moving else 1.0
    return clampf(base_accuracy * (1.0 - suppression * 0.55) * move_factor, 0.12, 0.98)

static func suppression_from_hit(damage: float, target_vehicle: bool) -> float:
    return clampf(damage / (260.0 if target_vehicle else 85.0), 0.02, 0.25)

static func morale_retreat_needed(health: float, maximum: float, suppression: float, is_vehicle: bool) -> bool:
    if is_vehicle:
        return health < maximum * 0.20 and suppression > 0.55
    return health < maximum * 0.35 and suppression > 0.55
