extends RefCounted
## Physics preflight for an already fitted floor route. It never moves a
## unit, changes collision masks, or manipulates the existing door.
const QUERY_MARGIN := .012
const MAX_ROUTE_POINTS := 12
const MAX_SEGMENT := 20.

static func can_traverse(space: PhysicsDirectSpaceState3D, floor_points: PackedVector3Array,
		capsule: CapsuleShape3D, center_offset: Vector3, mask: int,
		excludes: Array[RID] = []) -> bool:
	if not Engine.is_in_physics_frame() or not is_instance_valid(space) or not capsule 			or floor_points.size()<2 or floor_points.size()>MAX_ROUTE_POINTS or mask<=0 			or not center_offset.is_finite() or capsule.radius<=0. or capsule.height<2.*capsule.radius:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.exclude = excludes
	query.collision_mask = mask
	query.collide_with_areas = false
	query.margin = QUERY_MARGIN
	for i in floor_points.size():
		var point := floor_points[i]
		if not point.is_finite():
			return false
		query.transform = Transform3D(Basis.IDENTITY,point+center_offset)
		query.motion = Vector3.ZERO
		if not space.intersect_shape(query,1).is_empty():
			return false
		if i+1==floor_points.size():
			continue
		var next_point := floor_points[i+1]
		var motion := next_point-point
		if not motion.is_finite() or motion.length_squared() > MAX_SEGMENT*MAX_SEGMENT:
			return false
		if motion.length_squared()<.000001:
			continue
		query.motion = motion
		var fractions: PackedFloat32Array = space.cast_motion(query)
		if fractions.size()!=2 or fractions[0]<.99999:
			return false
	return true
