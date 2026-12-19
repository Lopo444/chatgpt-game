extends Node3D
## Diagnostic-only input bridge. No global input listener and no actor movement.
const SLOTS := preload("res://src/tactical/generation/indoor_interaction_slots.gd")
const PICK_RADIUS := .34
const PICK_HEIGHT := 1.05
const RAY_LIMIT := 120.
const CONTACT_EPSILON := .025
const PREVIEW_COLOR := Color(.12, .74, .93)
const BOOKED_COLOR := Color(.39, .89, .31)

var _enabled := false
var _registry: RefCounted
var _units: Dictionary = {}
var _requests: Dictionary = {}
var _markers: Dictionary = {}
var _marker_mesh: SphereMesh
var _serial := 0


## Explicit diagnostic configuration. Default adapter remains inert.
func configure(rows: Array[Dictionary], enabled := false) -> void:
    for unit in _requests.keys():
        _clear(unit)
    _registry = null
    _enabled = enabled
    if _enabled:
        _registry = SLOTS.new(rows)


func track(unit_id: String, pawn: Node3D) -> bool:
    if not _enabled or unit_id.is_empty() or not is_instance_valid(pawn) \
            or not is_inside_tree() or not pawn.is_inside_tree() \
            or pawn.get_world_3d() != get_world_3d() or _units.has(unit_id):
        return false
    _units[unit_id] = weakref(pawn)
    pawn.tree_exiting.connect(_forget.bind(unit_id, pawn.get_instance_id()), CONNECT_ONE_SHOT)
    return true


func _pawn(unit_id: String) -> Node3D:
    if not _units.has(unit_id):
        return null
    return _units[unit_id].get_ref() as Node3D


func _forget(unit_id: String, identity: int) -> void:
    var current := _pawn(unit_id)
    if current and current.get_instance_id() != identity:
        return
    _clear(unit_id)
    _units.erase(unit_id)


func apply_site_state(intact: bool, available_openings: Dictionary = {}) -> void:
    if not _enabled:
        return
    _registry.apply_state(intact, available_openings)
    for unit_id in _requests.keys():
        if _find(_requests[unit_id].slot, unit_id).is_empty():
            _clear(unit_id)


## Accept one explicitly passed, unhandled pressed RMB event in this viewport.
## Physics queries are expected on the main physics tick, not an input thread.
func accept_click(unit_id: String, camera: Camera3D, event: InputEvent,
        collision_mask: int = 1) -> String:
    var pawn := _pawn(unit_id)
    if not _enabled or not pawn or not is_instance_valid(camera) or not camera.is_inside_tree() \
            or camera.get_world_3d() != get_world_3d() or not event is InputEventMouseButton \
            or event.button_index != MOUSE_BUTTON_RIGHT or not event.pressed \
            or collision_mask <= 0:
        return ""
    var click: Vector2 = event.position
    if not click.is_finite() or not camera.get_viewport().get_visible_rect().has_point(click):
        return ""
    var origin := camera.project_ray_origin(click)
    var ray := camera.project_ray_normal(click)
    if not origin.is_finite() or not ray.is_finite() or ray.length_squared() < .5:
        return ""
    var clearance := RAY_LIMIT
    var end := origin + ray * RAY_LIMIT
    var omitted: Array[RID] = []
    if pawn is CollisionObject3D:
        omitted.append(pawn.get_rid())
    var query := PhysicsRayQueryParameters3D.create(origin, end, collision_mask, omitted)
    query.hit_from_inside = true
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        clearance = origin.distance_to(hit.position)
    var picked := ""
    var best_depth := INF
    var best_offset := INF
    for row: Dictionary in _registry.rank(to_local(origin), "", unit_id):
        var world_anchor := to_global(_target(row))
        var delta := world_anchor - origin
        var depth := delta.dot(ray)
        var offset := (delta - ray * depth).length_squared()
        if depth <= 0. or depth > clearance + CONTACT_EPSILON or offset > PICK_RADIUS ** 2:
            continue
        if offset < best_offset or (offset == best_offset and (depth < best_depth \
                or (depth == best_depth and row.id < picked))):
            best_depth = depth
            best_offset = offset
            picked = row.id
    if not picked.is_empty() and request(unit_id, picked):
        return picked
    return ""


## Same request path for mouse and game-agent callers. Preview has no ownership.
## A canceled/invalid replacement never moves a pawn or books a second slot.
func request(unit_id: String, slot_id: String) -> bool:
    var row := _find(slot_id, unit_id)
    if row.is_empty():
        return false
    var existing: Dictionary = _requests.get(unit_id, {})
    if existing.get("slot") == slot_id:
        return true # Retries keep the same phase/token (including booked state).
    if existing.get("phase") == "reserved":
        return false # A different click cannot release a committed owner.
    _clear(unit_id)
    _serial += 1
    _requests[unit_id] = {"slot": slot_id, "phase": "pending", "token": _serial}
    _present(unit_id, row, PREVIEW_COLOR)
    return true


## Future movement code must call this only after actual valid arrival.
## The diagnostic controls acceptance explicitly and never moves the pawn itself.
func commit(unit_id: String, token: int) -> bool:
    if not _enabled or not _requests.has(unit_id) or _requests[unit_id].token != token:
        return false
    if _requests[unit_id].phase == "reserved":
        return true
    var slot_id: String = _requests[unit_id].slot
    var row := _find(slot_id, unit_id)
    if row.is_empty() or not _registry.reserve(slot_id, unit_id):
        _clear(unit_id)
        return false
    _requests[unit_id]["phase"] = "reserved"
    _present(unit_id, row, BOOKED_COLOR)
    # A successful claim also invalidates other previews of the same physical space.
    for other in _requests.keys():
        if other != unit_id and _find(_requests[other].slot, other).is_empty():
            _clear(other)
    return true


func cancel(unit_id: String, token: int) -> bool:
    if not _requests.has(unit_id) or _requests[unit_id].token != token:
        return false
    _clear(unit_id)
    return true


func _clear(unit_id: String) -> void:
    if _registry:
        _registry.release(unit_id)
    _requests.erase(unit_id)
    if _markers.has(unit_id):
        var old: MeshInstance3D = _markers[unit_id]
        old.hide()
        old.queue_free()
        _markers.erase(unit_id)


func status(unit_id: String) -> Dictionary:
    return _requests.get(unit_id, {}).duplicate()


func marker(unit_id: String) -> MeshInstance3D:
    return _markers.get(unit_id)


func _find(slot_id: String, unit_id: String) -> Dictionary:
    if not _enabled or slot_id.is_empty() or not _pawn(unit_id) or not is_inside_tree():
        return {}
    for row: Dictionary in _registry.rank(Vector3.ZERO, "", unit_id):
        if row.id == slot_id:
            return row
    return {}


static func _target(row: Dictionary) -> Vector3:
    return row.get("view_target", row.hold + Vector3.UP * PICK_HEIGHT)


func _present(unit_id: String, row: Dictionary, color: Color) -> void:
    var node := marker(unit_id)
    if not node:
        if not _marker_mesh:
            _marker_mesh = SphereMesh.new()
            _marker_mesh.radius = .10
            _marker_mesh.height = .20
            _marker_mesh.radial_segments = 8
            _marker_mesh.rings = 4
        node = MeshInstance3D.new()
        node.mesh = _marker_mesh
        var material := StandardMaterial3D.new()
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        node.material_override = material
        add_child(node)
        _markers[unit_id] = node
    node.position = _target(row)
    node.material_override.albedo_color = color
