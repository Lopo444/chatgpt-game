extends RefCounted
## Exact Grade C visual-only door split for the reviewed raw Godot 4.4.1 GLTF
## import. This does not add collisions, mutate a fixture, or move an actor.
## The caller must hash the source bytes it actually imports and pass that hash;
## matching filenames, counts, and unverified claims of provenance are not enough.

const RAW_SHA256 := "7260f6cfd42422fda2d2d48eb4048506aa63620d73afbf7bf678db2c08296ff0"
const SOURCE_VERTEX_COUNT := 5744
const SOURCE_INDEX_COUNT := 8904
const LEAF_INDEX_BEGIN := 1276 * 3
const LEAF_INDEX_END := 1372 * 3
const LEAF_VERTEX_BEGIN := 2256
const LEAF_VERTEX_END := 2448
const HINGE := Vector3(0.760, 0.034222991, 3.236)
const STOCK_REGISTER := Vector3(0.8450003, 0.015, 3.2941027)
const FIT_SCALE := Vector3(1.1692307692307693, 1.0261603375527426, 1.0)

# Full hashes of the GlTFDocument-imported packed arrays, NOT hashes of the
# source glTF accessors. Godot reverses imported triangle winding and cooks
# tangents, packed colours and normals. Different importer ordering or packed
# values must fail closed rather than assuming the contiguous ranges still fit.
const IMPORT_FORMAT := 34896613407
const IMPORT_FIELD_HASHES := {
	Mesh.ARRAY_VERTEX: "3995633ec9df6d06b05b314f2b77cac06a0e38dddc2ce3daf1c928188b7e6d16",
	Mesh.ARRAY_NORMAL: "59e2660403e2a3c62d0716c0b8c9dae8260b0e39e0a5da2744de9bc53859fe76",
	Mesh.ARRAY_TANGENT: "8b2b8824875146cd4808520ad4ef6a2c017af06665bd75319df62fcb8a86706e",
	Mesh.ARRAY_COLOR: "f36a5819e1fc0eedffde40b37387daf8874f47a9daa6df19cc9bd23c99e83a2a",
	Mesh.ARRAY_TEX_UV: "3bb6d91607302fded1306bc20872d3942cee0be0388f3ee5b0e4c156ec369f06",
	Mesh.ARRAY_INDEX: "30ca75f3fe132967e301708e966e8a245732790c2e9b96f2bc66637668608af6",
}
const IMPORT_ATLAS_HASH := "4c864d8584dac452345a7cef1849a18c2b821e3f8f261e78551a500afebc550f"


static func split(source: Mesh, raw_sha256: String) -> Dictionary:
	if raw_sha256 != RAW_SHA256:
		return _fail("raw Grade C source does not match the reviewed GLB")
	if not source is ArrayMesh or source.get_surface_count() != 1:
		return _fail("expected one imported ArrayMesh surface")
	var mesh := source as ArrayMesh
	if mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES or mesh.surface_get_format(0) != IMPORT_FORMAT:
		return _fail("imported Grade C primitive or packing format differs")
	var arrays := mesh.surface_get_arrays(0)
	if arrays.size() != Mesh.ARRAY_MAX:
		return _fail("imported Grade C array layout differs")
	for i in range(Mesh.ARRAY_MAX):
		if IMPORT_FIELD_HASHES.has(i):
			var array: Variant = arrays[i]
			if array == null or _sha(array.to_byte_array()) != IMPORT_FIELD_HASHES[i]:
				return _fail("imported Grade C array order or attributes differ at field %d" % i)
		elif arrays[i] != null:
			return _fail("unexpected extra imported Grade C vertex field %d" % i)
	var paint := mesh.surface_get_material(0) as StandardMaterial3D
	if not _is_reviewed_material(paint):
		return _fail("imported Grade C atlas or material differs")

	var original_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var shell_indices := PackedInt32Array()
	shell_indices.resize(SOURCE_INDEX_COUNT - (LEAF_INDEX_END - LEAF_INDEX_BEGIN))
	var leaf_indices := PackedInt32Array()
	leaf_indices.resize(LEAF_INDEX_END - LEAF_INDEX_BEGIN)
	var used := PackedByteArray()
	used.resize(LEAF_VERTEX_END - LEAF_VERTEX_BEGIN)
	var shell_i := 0
	for i in range(original_indices.size()):
		var v := original_indices[i]
		var is_leaf_vertex := v >= LEAF_VERTEX_BEGIN and v < LEAF_VERTEX_END
		if (i >= LEAF_INDEX_BEGIN and i < LEAF_INDEX_END) != is_leaf_vertex:
			return _fail("leaf/shell index ownership no longer matches the verified slice")
		if is_leaf_vertex:
			leaf_indices[i - LEAF_INDEX_BEGIN] = v - LEAF_VERTEX_BEGIN
			used[v - LEAF_VERTEX_BEGIN] = 1
		else:
			shell_indices[shell_i] = v
			shell_i += 1
	if shell_i != shell_indices.size() or used.count(0) != 0:
		return _fail("leaf/shell index membership is incomplete")

	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var leaf_points := points.slice(LEAF_VERTEX_BEGIN, LEAF_VERTEX_END)
	var leaf_norms := norms.slice(LEAF_VERTEX_BEGIN, LEAF_VERTEX_END)
	var leaf_tangents := tangents.slice(LEAF_VERTEX_BEGIN * 4, LEAF_VERTEX_END * 4)
	for i in range(leaf_points.size()):
		leaf_points[i] = (leaf_points[i] - STOCK_REGISTER) * FIT_SCALE
		var normal := (leaf_norms[i] / FIT_SCALE).normalized()
		leaf_norms[i] = normal
		var k := 4 * i
		var tangent := Vector3(leaf_tangents[k], leaf_tangents[k+1], leaf_tangents[k+2]) * FIT_SCALE
		tangent = (tangent - normal * tangent.dot(normal)).normalized()
		leaf_tangents[k] = tangent.x
		leaf_tangents[k+1] = tangent.y
		leaf_tangents[k+2] = tangent.z
		# W (the handedness sign) is invariant under this positive scale.

	# Preserve the full shell attributes and supported stock bounds exactly;
	# the now-unreferenced stock leaf vertices cannot produce triangles.
	var shell := _copy_packed_shell(mesh, original_indices, shell_indices)
	if shell == null:
		return _fail("reviewed packed shell surface could not be copied exactly")
	var leaf_arrays := []
	leaf_arrays.resize(Mesh.ARRAY_MAX)
	leaf_arrays[Mesh.ARRAY_VERTEX] = leaf_points
	leaf_arrays[Mesh.ARRAY_NORMAL] = leaf_norms
	leaf_arrays[Mesh.ARRAY_TANGENT] = leaf_tangents
	leaf_arrays[Mesh.ARRAY_COLOR] = colors.slice(LEAF_VERTEX_BEGIN, LEAF_VERTEX_END)
	leaf_arrays[Mesh.ARRAY_TEX_UV] = uv.slice(LEAF_VERTEX_BEGIN, LEAF_VERTEX_END)
	leaf_arrays[Mesh.ARRAY_INDEX] = leaf_indices
	var leaf := ArrayMesh.new()
	leaf.resource_name = "Grade C fitted existing oak leaf (visual only)"
	leaf.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, leaf_arrays)
	if shell.get_surface_count() != 1 or leaf.get_surface_count() != 1:
		return _fail("the split meshes could not be created")
	shell.surface_set_material(0, paint)
	leaf.surface_set_material(0, paint)
	return {
		"ok": true, "error": "", "shell": shell, "leaf": leaf,
		"hinge": HINGE, "open_yaw": 0.0, "closed_yaw": PI,
	}


# Use the ArrayMesh 4.4.1 packed serialization rather than re-encoding a
# second time: unpack+repack can quantize untouched shell normals/tangents.
# The exact format and every decoded source attribute already passed checks.
# Reject unrecognized serialization or LODs; do not fall back to rebuilding.
static func _copy_packed_shell(mesh: ArrayMesh, original_indices: PackedInt32Array, shell_indices: PackedInt32Array) -> ArrayMesh:
	var surfaces: Variant = mesh.get("_surfaces")
	if not surfaces is Array or surfaces.size() != 1 or not surfaces[0] is Dictionary:
		return null
	var packed: Dictionary = surfaces[0].duplicate()
	if packed.get("format") != IMPORT_FORMAT or packed.get("index_count") != SOURCE_INDEX_COUNT 			or packed.get("vertex_count") != SOURCE_VERTEX_COUNT or packed.has("lods") 			or not packed.get("index_data") is PackedByteArray:
		return null
	var index_data: PackedByteArray = packed.index_data
	if index_data.size() != SOURCE_INDEX_COUNT * 2:
		return null
	for i in range(SOURCE_INDEX_COUNT):
		if index_data.decode_u16(i * 2) != original_indices[i]:
			return null
	var rest := index_data.slice(0, LEAF_INDEX_BEGIN * 2)
	rest.append_array(index_data.slice(LEAF_INDEX_END * 2))
	packed.index_data = rest
	packed.index_count = shell_indices.size()
	var shell := ArrayMesh.new()
	shell.resource_name = "Grade C kitchen shell (existing leaf removed)"
	shell.set("_surfaces", [packed])
	if shell.get_surface_count() != 1 or shell.surface_get_arrays(0)[Mesh.ARRAY_INDEX] != shell_indices:
		return null
	return shell

static func _is_reviewed_material(paint: StandardMaterial3D) -> bool:
	if paint == null or paint.albedo_texture == null:
		return false
	if not paint.vertex_color_use_as_albedo or paint.vertex_color_is_srgb \
			or paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			or paint.cull_mode != BaseMaterial3D.CULL_DISABLED or paint.albedo_color != Color.WHITE \
			or not is_equal_approx(paint.roughness, 0.89) or not is_zero_approx(paint.metallic):
		return false
	var image := paint.albedo_texture.get_image()
	return image != null and image.get_size() == Vector2i(1024, 1024) \
		and not image.has_mipmaps() and _sha(image.get_data()) == IMPORT_ATLAS_HASH


static func _sha(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()


static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
