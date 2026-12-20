extends RefCounted
## Explicit evacuation only. Do not change right-click order start predictions
## or expose unverified decorative interiors as traversable geometry.
const Entry := preload("res://src/tactical/entry_zone.gd")
const EXIT_GAP := 1.6
const LATERAL_ORDER := [0.,-1.,1.,-2.,2.]
const DEPTH_ORDER := [0.,1.,2.]

static func pick(field, item: Dictionary, unit: TacticalUnit, placed: Array[Vector3]) -> Vector3:
	var garrison = item.garrison
	var ordered: Array[int] = [unit.doorway]
	for door in garrison.entrances.size():
		if door!=unit.doorway:
			ordered.append(door)
	for door: int in ordered:
		if door<0 or door>=garrison.entrances.size() or door==garrison.blocked:
			continue
		var threshold: Vector3 = field.doorway_point(item,door)
		var forward: Vector3 = threshold-item.position
		forward.y=0.
		if forward.length_squared()<.01:
			continue
		forward=forward.normalized()
		var lateral := Vector3(-forward.z,0.,forward.x)
		for depth: float in DEPTH_ORDER:
			for lane: float in LATERAL_ORDER:
				var p := threshold+(forward*depth+lateral*lane)*EXIT_GAP
				p.y=field.terrain_height_at(p)+.08
				if _clear(field,threshold+Vector3.UP*.08,p,unit,placed):
					return p
	return Vector3.INF

static func _clear(field, anchor: Vector3, point: Vector3, unit: TacticalUnit, placed: Array[Vector3]) -> bool:
	var edge: float = field.battlefield_half-2.
	if maxf(absf(point.x),absf(point.z))>edge or not Entry.clear(field,point,"infantry"):
		return false
	for p: Vector3 in placed:
		if Vector2(p.x-point.x,p.z-point.z).length_squared()<EXIT_GAP*EXIT_GAP-.0001:
			return false
	# A seated body still has its actual capsule resource; only layers are zero.
	var body: CollisionShape3D
	for child in unit.get_children():
		if child is CollisionShape3D and not child.disabled and child.shape is CapsuleShape3D:
			body=child
			break
	if body==null:
		return false
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape=body.shape
	probe.margin=.03
	probe.transform=Transform3D(body.global_basis,point+unit.global_basis*body.position)
	probe.collision_mask=7
	var excluded: Array[RID] = [unit.get_rid()]
	probe.exclude=excluded
	var world: PhysicsDirectSpaceState3D=field.get_world_3d().direct_space_state
	if not world.intersect_shape(probe,1).is_empty():
		return false
	# Static approach only: people on the precise doorstep should not prevent
	# choosing a neighboring clear spot. Curtain walls, fences and hard
	# geometry must not be bypassed simply because the endpoint is free.
	probe.collision_mask=1
	probe.transform.origin=anchor+unit.global_basis*body.position
	if not world.intersect_shape(probe,1).is_empty():
		return false
	probe.motion=point-anchor
	if probe.motion.length_squared()>.0001:
		var travel: PackedFloat32Array=world.cast_motion(probe)
		if travel.size()!=2 or travel[0]<.999:
			return false
	return true