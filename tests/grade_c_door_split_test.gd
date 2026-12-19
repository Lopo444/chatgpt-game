extends SceneTree
## Explicit headless direct-GLTF import of the pinned source. No editor
## import, scene launch, fixture mutation, or runtime adapter.
const Split = preload("res://src/tactical/generation/grade_c_door_split.gd")
const FIXTURE := "res://assets/review_fixtures/kitchen/cottage_kitchen_grade_c.glb"


func _initialize() -> void:
	var report := _run()
	if report != "":
		printerr("grade_c_door_split_test: ", report)
		quit(1)
	else:
		print("grade_c_door_split_test: actual raw GLTFDocument import; exact 2872 shell / 96 leaf triangles, original material, refits, and fail-closed checks passed.")
		quit(0)


func _run() -> String:
	var file_sha := FileAccess.get_sha256(FIXTURE)
	if file_sha != Split.RAW_SHA256:
		return "fixture raw source digest changed"
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(FIXTURE, state) != OK:
		return "raw Grade C direct import failed"
	var stage := doc.generate_scene(state)
	var imported := stage.find_children("*", "MeshInstance3D", true, false)
	if imported.size() != 1:
		stage.free()
		return "expected one original imported mesh node"
	var original := (imported[0] as MeshInstance3D).mesh as ArrayMesh
	var result := _check_import(original, file_sha)
	stage.free()
	return result


func _check_import(original: ArrayMesh, file_sha: String) -> String:
	if Split.split(original, "some other fixture").ok or Split.split(null, file_sha).ok:
		return "accepted a wrong raw digest or missing source"
	var split := Split.split(original, file_sha)
	if not split.ok:
		return "reviewed fixture rejected: " + str(split.error)
	var shell: ArrayMesh = split.shell
	var leaf: ArrayMesh = split.leaf
	var old := original.surface_get_arrays(0)
	var wall := shell.surface_get_arrays(0)
	var door := leaf.surface_get_arrays(0)
	if wall[Mesh.ARRAY_INDEX].size() != 2872 * 3 or door[Mesh.ARRAY_INDEX].size() != 96 * 3 \
			or door[Mesh.ARRAY_VERTEX].size() != 192:
		return "wrong split triangle / moving vertex budget"
	var paint := original.surface_get_material(0)
	if paint != shell.surface_get_material(0) or paint != leaf.surface_get_material(0):
		return "material or embedded atlas is not shared by identity"
	if shell.get_aabb() != original.get_aabb():
		return "static shell bounds changed"
	var old_indices: PackedInt32Array = old[Mesh.ARRAY_INDEX]
	var stock_shell: PackedInt32Array = old_indices.slice(0, 1276 * 3)
	stock_shell.append_array(old_indices.slice(1372 * 3))
	if wall[Mesh.ARRAY_INDEX] != stock_shell:
		return "remaining shell indices or winding changed"
	for k in range(Mesh.ARRAY_MAX):
		if k != Mesh.ARRAY_INDEX and old[k] != wall[k]:
			return "immutable shell attribute differs at field " + str(k)
	var old_bytes: Dictionary = original.get("_surfaces")[0]
	var shell_bytes: Dictionary = shell.get("_surfaces")[0]
	for k in old_bytes.keys():
		if k not in ["index_data", "index_count"] and old_bytes[k] != shell_bytes.get(k):
			return "packed stock surface differs at " + str(k)
	for i in range(door[Mesh.ARRAY_INDEX].size()):
		if door[Mesh.ARRAY_INDEX][i] != old_indices[i + 1276 * 3] - 2256:
			return "fitted leaf mesh does not preserve original triangle order"
	for i in range(192):
		if door[Mesh.ARRAY_TEX_UV][i] != old[Mesh.ARRAY_TEX_UV][2256+i] \
				or door[Mesh.ARRAY_COLOR][i] != old[Mesh.ARRAY_COLOR][2256+i]:
			return "fitted leaf no longer uses corresponding authored vertex UV and tint"
		var expected: Vector3 = (old[Mesh.ARRAY_VERTEX][2256+i] - Split.STOCK_REGISTER) * Split.FIT_SCALE
		if not door[Mesh.ARRAY_VERTEX][i].is_equal_approx(expected):
			return "wrong fitted vertex in original pivot coordinates"
	var hinge: Vector3 = split.hinge
	var closed := Basis(Vector3.UP, split.closed_yaw)
	var parked := Basis(Vector3.UP, split.open_yaw)
	var closed_box := _bounds(door[Mesh.ARRAY_VERTEX], closed, hinge)
	var open_box := _bounds(door[Mesh.ARRAY_VERTEX], parked, hinge)
	if closed_box.position.distance_to(Vector3(-.760, .034222991, 3.194)) > .0003 \
			or closed_box.end.distance_to(Vector3(.760, 2.466222991, 3.345)) > .0003:
		return "closed visual fit does not match reviewed doorway envelope %s" % [closed_box]
	if open_box.position.distance_to(Vector3(.760, .034222991, 3.127)) > .0003 \
			or open_box.end.distance_to(Vector3(2.280, 2.466222991, 3.278)) > .0003:
		return "parked visual fit does not match reviewed envelope"

	# Same counts, material, and claimed raw hash cannot authorize a second
	# mesh with different imported ordering or attributes.
	var transposed := old.duplicate()
	var wrong_indices: PackedInt32Array = old_indices.duplicate()
	var tmp := wrong_indices[1276*3]
	wrong_indices[1276*3] = wrong_indices[1276*3+1]
	wrong_indices[1276*3+1] = tmp
	transposed[Mesh.ARRAY_INDEX] = wrong_indices
	var bad := ArrayMesh.new()
	bad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, transposed)
	bad.surface_set_material(0, paint)
	if Split.split(bad, file_sha).ok:
		return "accepted imported mesh with wrong leaf membership/winding"
	var wrong_material := paint.duplicate() as StandardMaterial3D
	wrong_material.vertex_color_is_srgb = true
	original.surface_set_material(0, wrong_material)
	var wrong_paint_result := Split.split(original, file_sha)
	original.surface_set_material(0, paint)
	if wrong_paint_result.ok:
		return "accepted a different material/atlas configuration"
	# No split call changes the stock fixture arrays.
	if original.surface_get_arrays(0)[Mesh.ARRAY_INDEX] != old_indices:
		return "source index array was mutated"
	return ""


func _bounds(points: PackedVector3Array, basis: Basis, shift: Vector3) -> AABB:
	var b := AABB(shift + basis * points[0], Vector3.ZERO)
	for p in points:
		b = b.expand(shift + basis * p)
	return b
