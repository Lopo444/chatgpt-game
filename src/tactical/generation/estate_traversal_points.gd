extends RefCounted
## Immutable, estate-local route proposals. These are not assignments; the
## active caller must sweep the real capsule and establish a free exit.
const SLOTS := preload("res://src/tactical/generation/indoor_interaction_slots.gd")
const FIXTURE := preload("res://src/tactical/generation/cottage_walkin_fixture.gd")

static func build(layout: Dictionary, site_id: String, size: Vector3, floor_y: float,
		registered := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not registered or site_id.is_empty() or not size.is_finite() or not is_finite(floor_y):
		return result
	var spec := {"version":FIXTURE.VERSION,"size":size,"door_x":0.,"layout":layout}
	var slots := SLOTS.build(spec, site_id, floor_y,true)
	if slots.is_empty():
		return result
	var front := size.z*.5
	var aisle: Rect2 = layout.aisle
	if not aisle.has_point(Vector2(0,front-.70)):
		return result
	for slot: Dictionary in slots:
		var hold: Vector3 = slot.hold
		var approach: Vector3 = slot.approach
		if not aisle.has_point(Vector2(0,approach.z)) or aisle.grow(SLOTS.INSET).has_point(Vector2(hold.x,hold.z)):
			continue
		var path := PackedVector3Array([Vector3(0.,floor_y,front+.13),Vector3(0.,floor_y,front-.70),
			Vector3(0.,floor_y,approach.z),approach,hold])
		result.append({"slot":slot,"local_route":path})
	return result

static func world_route(rows: PackedVector3Array, building_pose: Transform3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	if not building_pose.origin.is_finite() or not building_pose.basis.is_finite() 			or not building_pose.basis.is_equal_approx(building_pose.basis.orthonormalized()) 			or building_pose.basis.determinant()<=0.:
		return points
	for point: Vector3 in rows:
		if not point.is_finite():
			return PackedVector3Array()
		points.append(building_pose*point)
	return points
