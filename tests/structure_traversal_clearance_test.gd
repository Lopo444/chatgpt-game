extends SceneTree

const Clearance = preload("res://src/tactical/generation/structure_traversal_clearance.gd")

func _initialize() -> void:
	run.call_deferred()

func box(size: Vector3, point: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	body.position = point
	body.add_child(node)
	root.add_child(body)
	return body

func run() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = .55
	capsule.height = 2.3
	var offset := Vector3.UP*1.18
	var lane := PackedVector3Array([Vector3(0,0,2),Vector3.ZERO,Vector3(0,0,-2),Vector3(2,0,-2)])
	var floor_body := box(Vector3(12,.2,12),Vector3(0,-.10,0))
	var left := box(Vector3(1,2.9,.28),Vector3(-1.17,1.45,0))
	var right := box(Vector3(1,2.9,.28),Vector3(1.17,1.45,0))
	var wall := box(Vector3(1.3,2.5,.18),Vector3(0,1.25,0))
	await physics_frame
	await physics_frame
	var space := left.get_world_3d().direct_space_state
	var checks := [
		not Clearance.can_traverse(space,lane,capsule,offset,1),
		Clearance.can_traverse(space,lane,capsule,offset,1,[wall.get_rid()]),
		not Clearance.can_traverse(space,PackedVector3Array([Vector3(-1.17,0,0),Vector3(0,0,2)]),capsule,offset,1),
		not Clearance.can_traverse(space,PackedVector3Array([Vector3.INF,Vector3.ZERO]),capsule,offset,1)]
	var occupant := box(Vector3(1.,1.85,1.),Vector3(2.,.925,-2.))
	await physics_frame
	await physics_frame
	checks.append(not Clearance.can_traverse(space,lane,capsule,offset,1,[wall.get_rid()]))
	checks.append(Clearance.can_traverse(space,lane,capsule,offset,1,[wall.get_rid(),occupant.get_rid()]))
	for node in [floor_body,left,right,wall,occupant]:
		node.free()
	var failures := checks.count(false)
	print("Structure traversal preflight checks=",checks.size()," failures=",failures)
	if failures:
		printerr(checks)
	quit(int(failures>0))
