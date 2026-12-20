extends RefCounted
## Read-only local movement-profile overlap adapter for the fictional game.
## A failed or foreign profile yields INVALID and never substitutes a miss.
const Q := preload("res://src/tactical/generation/structure_panel_obstruction.gd")

static func query(root: StaticBody3D, certified: Transform3D, bounds: AABB,
        layer: int, from: Vector3, to: Vector3) -> Dictionary:
    if not Engine.is_in_physics_frame() or not is_instance_valid(root) \
            or not root.is_inside_tree() or root.is_queued_for_deletion() \
            or not root.global_transform.is_equal_approx(certified) \
            or not certified.is_finite() or not bounds.is_finite() \
            or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<=0. \
            or not from.is_finite() or not to.is_finite() or from.is_equal_approx(to) \
            or layer<=0 or layer>0x80000000 or layer!=(layer&-layer):
        return {"state":Q.State.INVALID}
    var inverse := certified.affine_inverse()
    var local_from := inverse*from
    var local_to := inverse*to
    # Cheap shape-volume rejection avoids a physics-world query outside
    # the exact pilot, even when a broad obstacle cell includes it.
    if not bounds.has_point(local_from) and not bounds.has_point(local_to) \
            and bounds.intersects_segment(local_from,local_to)==null:
        return {"state":Q.State.MISS}
    var query := PhysicsRayQueryParameters3D.create(from,to,layer)
    query.hit_from_inside = true
    var ray := root.get_world_3d().direct_space_state.intersect_ray(query)
    if ray.is_empty():
        return {"state":Q.State.MISS}
    var body := ray.get("collider") as StaticBody3D
    if not body or (body!=root and not root.is_ancestor_of(body)):
        return {"state":Q.State.INVALID}
    var point: Vector3 = ray.position
    if not point.is_finite():
        return {"state":Q.State.INVALID}
    return {"state":Q.State.HIT,"point":point,"distance":from.distance_to(point)}
