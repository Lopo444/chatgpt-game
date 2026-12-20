extends RefCounted
## Native short-segment check for an abstract building-state transfer.
## The caller supplies grounded feet points. Dynamic actors are excluded
## from this static sweep; their avoidance and spacing remain separate.

static func probe_for(unit: TacticalUnit) -> PhysicsShapeQueryParameters3D:
    for child in unit.get_children():
        if child is CollisionShape3D and not child.disabled and child.shape is CapsuleShape3D:
            var p := PhysicsShapeQueryParameters3D.new()
            p.shape = child.shape
            p.margin = .03
            p.transform = Transform3D(child.global_basis,unit.global_basis*child.position)
            p.collision_mask = 1
            var exclude: Array[RID] = [unit.get_rid()]
            p.exclude = exclude
            return p
    return null

static func clear_static(world: PhysicsDirectSpaceState3D, probe: PhysicsShapeQueryParameters3D, start: Vector3, finish: Vector3) -> bool:
    if probe==null or not start.is_finite() or not finish.is_finite():
        return false
    var local := probe.transform
    probe.motion=Vector3.ZERO
    probe.transform.origin=local.origin+start
    var clear := world.intersect_shape(probe,1).is_empty()
    if clear:
        probe.transform.origin=local.origin+finish
        clear = world.intersect_shape(probe,1).is_empty()
    if clear and start.distance_squared_to(finish)>.0001:
        probe.transform.origin=local.origin+start
        probe.motion=finish-start
        var travel := world.cast_motion(probe)
        clear = travel.size()==2 and travel[0]>=.999
    probe.transform=local
    probe.motion=Vector3.ZERO
    return clear
