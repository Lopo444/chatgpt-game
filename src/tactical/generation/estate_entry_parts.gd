extends RefCounted
## Detached, candidate-only geometry for a complete paired entry.
## Does not install any global state, replace the existing building, or bind a unit.
const VILLAGE := preload("res://src/tactical/generation/village_house.gd")
const LEAF := preload("res://src/tactical/generation/structure_hinged_leaf.gd")
const BACKING := preload("res://src/tactical/generation/structure_paired_backing.gd")
const CATALOG := preload("res://src/tactical/generation/rural_facade_catalog.gd")

static func front_pair(parent: Node3D, art: MeshInstance3D, layer: int, clear_glazing := false) -> Dictionary:
    if not is_instance_valid(parent) or not is_instance_valid(art) or not art.mesh \
            or not art.scale.is_finite() or not art.position.is_finite() \
            or minf(art.scale.x,minf(art.scale.y,art.scale.z))<=.0 \
            or not art.rotation.is_zero_approx() \
            or art.get_meta("rural_facade_id","")!=CATALOG.identifier(6):
        return {}
    var bundle := VILLAGE.new().make_paired_door_preview(6,3.12,true,clear_glazing)
    if bundle.is_empty():
        return {}
    # Stage everything unattached. If one part fails, callers receive no
    # sibling nodes or routes to clean up.
    var leaves: Array[StaticBody3D] = []
    var backing: StaticBody3D
    for part: Dictionary in bundle.parts:
        if part.face!="front":
            continue
        var mesh := baked_part(part,art.scale)
        var position: Vector3 = art.position+part.pivot*art.scale
        if part.role=="backing":
            backing = BACKING.build(mesh,position,layer)
        else:
            var open_yaw := PI*.5 if part.role=="leaf_left" else -PI*.5
            var leaf := LEAF.build(mesh,position,open_yaw,0.,layer)
            if leaf:
                leaves.append(leaf)
    var preview: MeshInstance3D = bundle.shell
    if not backing or leaves.size()!=2:
        preview.free()
        for leaf: StaticBody3D in leaves:
            leaf.free()
        if backing:
            backing.free()
        return {}
    preview.name = "EstateFrontEntryPreview"
    preview.transform = art.transform
    preview.material_override = art.material_override
    preview.layers = art.layers
    preview.cast_shadow = art.cast_shadow
    preview.gi_mode = art.gi_mode
    (backing.get_node("BackingVisual") as MeshInstance3D).material_override = art.material_override
    for leaf: StaticBody3D in leaves:
        (leaf.get_node("LeafVisual") as MeshInstance3D).material_override = art.material_override
        parent.add_child(leaf)
    parent.add_child(backing)
    parent.add_child(preview)
    return {"leaves":leaves,"backing":backing,"preview":preview,
        "glass_apertures":bundle.get("glass_apertures",[])}


static func baked_part(part: Dictionary, scale: Vector3) -> ArrayMesh:
    var body_mesh := ArrayMesh.new()
    var arrays: Array = part.mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    for i in vertices.size():
        vertices[i]=(vertices[i]-part.pivot)*scale
    for i in normals.size():
        normals[i]=(normals[i]/scale).normalized()
    arrays[Mesh.ARRAY_VERTEX]=vertices
    arrays[Mesh.ARRAY_NORMAL]=normals
    body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return body_mesh
