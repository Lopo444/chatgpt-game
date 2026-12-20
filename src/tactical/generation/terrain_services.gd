extends Node
class_name TacticalTerrainServices

var relief = preload("res://src/tactical/generation/impact_grid.gd").new()
var plan
const Region = preload("res://src/tactical/generation/regional_relief.gd")
var region: Region
var surface_vertices: PackedVector3Array
var surface_resolution := 0

# Match the mesh diagonal for visual placement without changing simulation heights.
func surface_height(p: Vector3) -> float:
    if not relief.samples.is_empty():
        if region and surface_resolution>0:
            return base_surface(p,true)
        var key: Vector2i = relief.cell(p)
        if relief.samples.has(key):
            return relief.elevation(p,key)
    return base_surface(p)

func base_surface(p: Vector3, include_impacts := false) -> float:
    var n := surface_resolution
    if n==0:
        return elevation_at(p)
    var grid := ((Vector2(p.x,p.z)/half_extent+Vector2.ONE)*(.5*n)).clampf(0.,float(n))
    var cell := Vector2i(grid).mini(n-1)
    # V2 already computes the base cell. Reuse it for the sparse overlay
    # instead of converting coordinates and clamping twice per height query.
    if include_impacts and relief.samples.has(cell):
        return relief.elevation(p,cell)
    var f := grid-Vector2(cell)
    var stride := n+1
    var i := cell.y*stride+cell.x
    var right := surface_vertices[i+1].y
    var down := surface_vertices[i+stride].y
    if f.x+f.y<=1.:
        return surface_vertices[i].y*(1.-f.x-f.y)+right*f.x+down*f.y
    return surface_vertices[i+stride+1].y*(f.x+f.y-1.)+right*(1.-f.y)+down*(1.-f.x)

var half_extent := 100.0
var elevation_scale := 8.0
var noise := FastNoiseLite.new()
var road_segments: Array[Dictionary] = []
var water_segments: Array[Dictionary] = []
var cover_features: Array[Dictionary] = []
var bridge_features: Array[Dictionary] = []

func configure(map_seed: int, bounds: float, height_scale: float) -> void:
    half_extent = bounds
    elevation_scale = height_scale
    noise.seed = map_seed + 911
    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    noise.frequency = 0.013
    noise.fractal_type = FastNoiseLite.FRACTAL_FBM
    noise.fractal_octaves = 5
    noise.fractal_gain = 0.48

func elevation_at(position: Vector3) -> float:
    if region and surface_resolution>0:
        return base_surface(position,not relief.samples.is_empty())
    if not relief.samples.is_empty():
        var key: Vector2i = relief.cell(position)
        if relief.samples.has(key):
            return relief.elevation(position,key)
    if region:
        var p := Vector2(position.x,position.z)
        return plan.foundation(p,region.graded(p,plan))
    var edge_falloff := 1.0 - clampf(maxf(absf(position.x), absf(position.z)) / maxf(half_extent, 1.0), 0.0, 1.0)
    return noise.get_noise_2d(position.x, position.z) * elevation_scale * (0.35 + edge_falloff * 0.65)

enum RainSurface { WATER, SOFT, HARD }

func rain_surface(p: Vector3) -> RainSurface:
    if _inside_any(p,bridge_features):
        return RainSurface.HARD
    if plan:
        var mark: Color = plan.sample(p)
        if mark.r > .23:
            return RainSurface.HARD if mark.g > .5 else RainSurface.SOFT
        return RainSurface.WATER if mark.a > .96 else RainSurface.SOFT
    if _inside_any(p,water_segments):
        return RainSurface.WATER
    return RainSurface.HARD if _inside_any(p,road_segments) else RainSurface.SOFT

func route_weight(p: Vector3, vehicle: bool) -> float:
    if plan:
        var hit: Color = plan.sample(p)
        if hit.r>.23:
            return 1.0
        if hit.a>.96:
            return 0.0
        return 1.35 if vehicle else 1.12
    if _inside_any(p, bridge_features):
        return 1.1
    if _inside_any(p, water_segments):
        return 0.0
    if _inside_any(p, road_segments):
        return 1.0
    return 1.35 if vehicle else 1.12

func clear_corridor(p: Vector3) -> bool:
    for offset in [Vector3.ZERO, Vector3.RIGHT*5, Vector3.LEFT*5, Vector3.FORWARD*5, Vector3.BACK*5]:
        if _inside_any(p+offset, road_segments) or _inside_any(p+offset, water_segments):
            return false
    return true

# The binary vehicle probe does not need the four elevation samples for
# slope-dependent speed. Maintain the same road / bridge precedence.
func blocks_movement(position: Vector3) -> bool:
    if plan:
        var hit: Color = plan.sample(position)
        return hit.r<=.23 and hit.a>.96
    return not _inside_any(position,bridge_features) and _inside_any(position,water_segments)

func movement_multiplier(position: Vector3, unit_kind: String) -> float:
    if plan:
        var hit: Color = plan.sample(position)
        if hit.r>.23:
            return 1.35 if unit_kind=="vehicle" else 1.12
        return 0.0 if hit.a>.96 else clampf(1.0-_slope_at(position)*.3,.65,1.0)
    if _inside_any(position, bridge_features):
        return 0.82 if unit_kind == "vehicle" else 0.90
    if _inside_any(position, water_segments):
        return 0.0
    if _inside_any(position, road_segments):
        return 1.35 if unit_kind == "vehicle" else 1.12
    var slope := _slope_at(position)
    var slope_penalty := clampf(1.0 - slope * (0.045 if unit_kind == "vehicle" else 0.025), 0.42, 1.0)
    return slope_penalty

func directional_cover(position: Vector3, incoming_direction: Vector3) -> float:
    var strongest := 1.0
    var normalized_incoming := incoming_direction.normalized()
    for feature in cover_features:
        var center: Vector3 = feature["position"]
        var offset := center - position
        offset.y = 0.0
        var distance := offset.length()
        if distance <= float(feature.get("influence", 7.0)) and distance > 0.05:
            var alignment := offset.normalized().dot(normalized_incoming)
            if alignment > 0.35:
                strongest = minf(strongest, float(feature.get("damage_factor", 0.70)))
    return strongest

func register_road(center: Vector3, size: Vector2, rotation_y: float) -> void:
    road_segments.append(_feature(center, size, rotation_y))

func register_water(center: Vector3, size: Vector2, rotation_y: float) -> void:
    water_segments.append(_feature(center, size, rotation_y))

func register_bridge(center: Vector3, size: Vector2, rotation_y: float) -> void:
    bridge_features.append(_feature(center, size, rotation_y))

func register_cover(position: Vector3, influence: float, damage_factor: float, facing: Vector3 = Vector3.ZERO) -> void:
    cover_features.append({"position": position, "influence": influence, "damage_factor": damage_factor, "facing": facing})

func _feature(center: Vector3, size: Vector2, rotation_y: float) -> Dictionary:
    return {"position": center, "size": size, "rotation": rotation_y}

func _inside_any(position: Vector3, features: Array[Dictionary]) -> bool:
    for feature in features:
        var delta := position - Vector3(feature["position"])
        var angle := -float(feature["rotation"])
        var local_x := delta.x * cos(angle) - delta.z * sin(angle)
        var local_z := delta.x * sin(angle) + delta.z * cos(angle)
        var size: Vector2 = feature["size"]
        if absf(local_x) <= size.x * 0.5 and absf(local_z) <= size.y * 0.5:
            return true
    return false

func _slope_at(position: Vector3) -> float:
    var step := 2.0
    var dx := elevation_at(position + Vector3(step, 0, 0)) - elevation_at(position - Vector3(step, 0, 0))
    var dz := elevation_at(position + Vector3(0, 0, step)) - elevation_at(position - Vector3(0, 0, step))
    return Vector2(dx, dz).length() / (step * 2.0)
