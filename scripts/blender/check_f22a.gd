extends SceneTree

const UNIT := preload("res://scenes/units/aircraft/f22a.tscn")

func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var unit := UNIT.instantiate() as CharacterBody3D
	root.add_child(unit)
	await physics_frame
	await physics_frame
	var visual := unit.get_node("Visual/f22a")
	var proxy := visual.get_node("collision") as MeshInstance3D
	var shape := unit.get_node("CollisionShape3D").shape as ConvexPolygonShape3D
	var query := PhysicsRayQueryParameters3D.create(Vector3.UP * 10, Vector3.DOWN * 10)
	var hit := unit.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.get("collider") != unit or not unit.input_ray_pickable or not unit.is_in_group("selectable"):
		push_error("Aircraft selection failed")
		quit(1)
		return
	if proxy.is_visible_in_tree() or shape.points.size() != 25:
		push_error("Invalid collision proxy")
		quit(1)
		return
	for point in proxy.mesh.get_faces():
		if not _matches_point(point, shape.points):
			push_error("Collision shape differs from exported hull")
			quit(1)
			return
	var controls: Node = unit.get_node(unit.get_meta("control_surfaces"))
	if controls.find_children("*", "MeshInstance3D").size() != 8 or not unit.has_node(unit.get_meta("landing_gear")):
		push_error("Missing movable mesh")
		quit(1)
		return
	var triangles := 0
	var lod_meshes := 0
	for mesh_node: MeshInstance3D in visual.find_children("*", "MeshInstance3D"):
		if mesh_node == proxy:
			continue
		var mat := mesh_node.get_active_material(0) as StandardMaterial3D
		if mat and mat.albedo_texture and mat.normal_texture and mat.roughness_texture:
			for texture in [mat.albedo_texture, mat.normal_texture, mat.roughness_texture]:
				if texture.get_width() <= 0 or texture.get_height() <= 0:
					push_error("Empty texture on " + mesh_node.name)
					quit(1)
					return
		if not mat or not mat.albedo_texture or not mat.normal_texture or not mat.roughness_texture:
			push_error("Missing texture on " + mesh_node.name)
			quit(1)
			return
		triangles += mesh_node.mesh.surface_get_array_index_len(0) / 3
		# Godot 4.4 stores distance/index-buffer pairs on imported ArrayMesh surfaces.
		var surface: Dictionary = mesh_node.mesh.get("_surfaces")[0]
		if not surface.get("lods", []).is_empty():
			lod_meshes += 1
	print("Visual triangles: ", triangles, "; meshes with automatic LODs: ", lod_meshes)
	quit(0 if triangles == 28666 and lod_meshes > 0 else 1)


func _matches_point(point: Vector3, points: PackedVector3Array) -> bool:
	for other in points:
		if point.distance_to(other) < 0.001:
			return true
	return false
