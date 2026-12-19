extends RefCounted
## Opt-in detached diagnostic only. No calls from live terrain, navigation or garrison.
const FIXTURE := preload("res://src/tactical/generation/cottage_walkin_fixture.gd")
const VERSION := 1
const RADIUS := .55 # Same capsule as the cottage traversal diagnostic.
const CLEARANCE := .035
const INSET := RADIUS + CLEARANCE
const SIDE_NAMES := ["left", "right", "rear", "front"]
const NORMALS := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

var _slots: Array[Dictionary] = []
var _bookings: Dictionary = {}
var _openings: Dictionary = {}
var _site_intact := false


## Markers must describe an explicit aperture, never an inferred garrison opening.
## edge: a SIDE_NAMES value; along: local z for side walls, x for end walls.
## The caller opts in, and supplies the current opening state separately.
static func build(profile: Dictionary, site_id: String, floor_y: float,
        enabled := false, apertures: Array = []) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    if not enabled or site_id.is_empty() or not is_finite(floor_y):
        return result
    if profile.get("version", 0) != FIXTURE.VERSION or not profile.get("size") is Vector3:
        return result
    var layout: Variant = profile.get("layout")
    if not layout is Dictionary or not layout.get("room") is Rect2 \
            or not layout.get("aisle") is Rect2 or not layout.get("props") is Array:
        return result
    var room: Rect2 = layout.room
    var aisle: Rect2 = layout.aisle
    var size: Vector3 = profile.size
    if not size.is_finite() or not room.is_finite() or not aisle.is_finite() \
            or room.size.x < 2. * INSET or room.size.y < 2. * INSET or not room.encloses(aisle):
        return result
    var usable := room.grow(-INSET)
    var props: Array[Rect2] = []
    for item in layout.props:
        if not item is Dictionary or not item.get("bounds") is Rect2:
            return []
        var bounds: Rect2 = item.bounds
        if not bounds.is_finite() or not room.encloses(bounds) or minf(bounds.size.x, bounds.size.y) <= 0.:
            return []
        props.append(bounds.grow(INSET))
    # Explicit opening IDs are unique across the site. Duplicate descriptors fail closed.
    var counts := {}
    for descriptor in apertures:
        if descriptor is Dictionary and descriptor.get("id") is String:
            var key: String = descriptor.id
            counts[key] = counts.get(key, 0) + 1
    for descriptor in apertures:
        if not descriptor is Dictionary:
            continue
        var id: Variant = descriptor.get("id")
        var edge: int = SIDE_NAMES.find(descriptor.get("edge"))
        var along: Variant = descriptor.get("along")
        var opening_width: Variant = descriptor.get("width")
        var sill: Variant = descriptor.get("sill")
        var head: Variant = descriptor.get("head")
        if not id is String or id.is_empty() or counts.get(id) != 1 or edge < 0 \
                or not _number(along) or not _number(opening_width) or not _number(sill) or not _number(head):
            continue
        if opening_width < .55 or sill < .2 or head > size.y or head - sill < .32:
            continue
        var tangent_min := room.position.y if edge < 2 else room.position.x
        var tangent_max := room.end.y if edge < 2 else room.end.x
        if along - opening_width * .5 < tangent_min or along + opening_width * .5 > tangent_max:
            continue
        if edge == 3 and absf(along - float(profile.get("door_x", 0.))) < (opening_width + FIXTURE.DOOR.x) * .5:
            continue
        var row := _slot(site_id, "window", id.uri_encode(), edge, along, room, aisle, usable, props, floor_y)
        if not row.is_empty():
            row["opening"] = id
            # Visual/camera target only, never a traversable waypoint outside the room.
            var target_height := clampf(1.55, sill + .10, head - .10)
            var wall := _edge_point(room, edge, along)
            row["view_target"] = Vector3(wall.x, floor_y + target_height, wall.y)
            result.append(row)
    for edge in SIDE_NAMES.size():
        var half_run := room.size.y * .5 if edge < 2 else room.size.x * .5
        for side in [-1, 1]:
            var row := _slot(site_id, "wall", "%s:%s" % [SIDE_NAMES[edge], side], edge,
                    side * half_run * .57, room, aisle, usable, props, floor_y)
            if not row.is_empty():
                result.append(row)
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
    return result


static func _number(value: Variant) -> bool:
    return (value is float or value is int) and is_finite(float(value))


static func _edge_point(room: Rect2, edge: int, along: float) -> Vector2:
    match edge:
        0: return Vector2(room.position.x, along)
        1: return Vector2(room.end.x, along)
        2: return Vector2(along, room.position.y)
        _: return Vector2(along, room.end.y)


static func _slot(site_id: String, kind: String, key: String, edge: int, along: float,
        room: Rect2, aisle: Rect2, usable: Rect2, props: Array[Rect2], floor_y: float) -> Dictionary:
    var normal: Vector2 = NORMALS[edge]
    var wall := _edge_point(room, edge, along)
    var hold := wall - normal * (INSET + .02)
    var approach := hold - normal * .48
    if not usable.has_point(hold) or not usable.has_point(approach):
        return {}
    # A booked position cannot block the centered entry aisle.
    if aisle.grow(INSET).has_point(hold):
        return {}
    for obstacle in props:
        if _hits_rect(approach, hold, obstacle):
            return {}
    return {"id": "%s/v%s/%s/%s" % [site_id.uri_encode(), VERSION, kind, key],
        "kind": kind, "edge": SIDE_NAMES[edge], "opening": "",
        "approach": Vector3(approach.x, floor_y, approach.y),
        "hold": Vector3(hold.x, floor_y, hold.y),
        "setup": Vector3(hold.x, floor_y, hold.y),
        "facing": Vector3(normal.x, 0., normal.y)}


static func _hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
    # Closed slab test: touching the inflated obstacle is not clearance.
    var d := b - a
    var near := 0.
    var far := 1.
    for axis in 2:
        if absf(d[axis]) < .0001:
            if a[axis] < rect.position[axis] or a[axis] > rect.end[axis]:
                return false
            continue
        var e := (rect.position[axis] - a[axis]) / d[axis]
        var f := (rect.end[axis] - a[axis]) / d[axis]
        near = maxf(near, minf(e, f))
        far = minf(far, maxf(e, f))
        if near > far:
            return false
    return true


## Resolve a local slot for a rigid (translated/rotated) accepted building.
## Data remains local internally; callers rank a click in the same local frame.
static func to_world(slot: Dictionary, pose: Transform3D) -> Dictionary:
    var placed := slot.duplicate()
    for key in ["approach", "hold", "setup", "view_target"]:
        if placed.has(key):
            placed[key] = pose * placed[key]
    placed["facing"] = (pose.basis * placed.facing).normalized()
    return placed


func _init(slots: Array[Dictionary]) -> void:
    _slots = slots.duplicate(true)


## Missing/unknown opening state is unavailable. Invalidation releases existing claims.
func apply_state(site_intact: bool, available_openings: Dictionary = {}) -> void:
    _site_intact = site_intact
    _openings = available_openings.duplicate()
    for row in _slots:
        if not _available(row):
            _bookings.erase(row.id)


func _available(row: Dictionary) -> bool:
    var state: Variant = _openings.get(row.opening, false)
    return _site_intact and (row.kind == "wall" or (state is bool and state))


func _occupied(row: Dictionary, occupant: String) -> bool:
    # Different semantic slots can share floor space. Reserve capsule clearance, not just IDs.
    for other in _slots:
        if not _bookings.has(other.id) or _bookings[other.id] == occupant:
            continue
        if other.id == row.id or other.hold.distance_squared_to(row.hold) < (2. * INSET) ** 2:
            return true
    return false


func rank(local_click: Vector3, kind := "", occupant := "") -> Array[Dictionary]:
    var choices: Array[Dictionary] = []
    if not local_click.is_finite():
        return choices
    for row in _slots:
        if (kind.is_empty() or kind == row.kind) and _available(row) and not _occupied(row, occupant):
            choices.append(row.duplicate())
    choices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        var aa: Vector3 = a.get("view_target", a.hold)
        var bb: Vector3 = b.get("view_target", b.hold)
        var da := Vector2(aa.x, aa.z).distance_squared_to(Vector2(local_click.x, local_click.z))
        var db := Vector2(bb.x, bb.z).distance_squared_to(Vector2(local_click.x, local_click.z))
        return a.id < b.id if da == db else da < db)
    return choices


func reserve(slot_id: String, occupant: String) -> bool:
    if occupant.is_empty():
        return false
    for row in _slots:
        if row.id == slot_id and _available(row) and not _occupied(row, occupant):
            release(occupant)
            _bookings[slot_id] = occupant
            return true
    return false


func release(occupant: String) -> void:
    for key in _bookings.keys():
        if _bookings[key] == occupant:
            _bookings.erase(key)


func claimed(slot_id: String) -> String:
    return _bookings.get(slot_id, "")
