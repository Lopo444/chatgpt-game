extends RefCounted
## Visual side of staged generated furnishings. A physics plan must be accepted
## before this detached mesh and its colliders are installed together.
const ROOMS := preload("res://src/tactical/generation/rural_room_layout.gd")
const SOURCE_FLOOR_TOP := .09
static var _finish: StandardMaterial3D

static func build(plan: Dictionary, local_floor: float) -> MeshInstance3D:
    if plan.is_empty() or not is_finite(local_floor):
        return null
    var geometry := ROOMS.furniture_mesh_for(plan)
    if not geometry or geometry.get_surface_count()!=1:
        return null
    var dims := geometry.get_aabb()
    if not dims.is_finite() or absf(dims.position.y-SOURCE_FLOOR_TOP)>.0001 \
        or geometry.surface_get_array_index_len(0)/3>1000:
        return null
    if not is_instance_valid(_finish):
        _finish = StandardMaterial3D.new()
        _finish.vertex_color_use_as_albedo = true
        _finish.roughness = .89
    var mesh := MeshInstance3D.new()
    mesh.name = "GeneratedEstateFurnishings"
    mesh.mesh = geometry
    mesh.position.y = local_floor-SOURCE_FLOOR_TOP
    mesh.material_override = _finish
    return mesh
