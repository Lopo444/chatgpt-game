extends RefCounted
## Visual batch for an explicitly verified, already loaded interior.
## The caller owns verification, opaque fallback, tree attachment and teardown.
## A pane must never own passage, hit layers, optical permission or navigation.

const SHADER := preload("res://src/tactical/generation/structure_glazing.gdshader")
const EDGE_INSET := .006
const MAX_APERTURES := 24
const MAX_PANES := 12
const MAX_DIMENSION := 32.0
static var _material: ShaderMaterial

## Rect x is local tangential distance (X on front/rear, Z on left/right).
## Rect y is the certified building-local elevation, including floor datum.
## Depth is measured inward from the exterior wall, never from world axes.
static func build(interior_owner: Node3D, size: Vector3, apertures: Array,
        verified_loaded := false, wall_thickness := .24, pane_depth := .106) -> MeshInstance3D:
    if not verified_loaded or not is_instance_valid(interior_owner) or not interior_owner.is_inside_tree()         or interior_owner.is_queued_for_deletion() or not size.is_finite()         or minf(size.x,minf(size.y,size.z))<.25 or maxf(size.x,maxf(size.y,size.z))>MAX_DIMENSION         or not is_finite(wall_thickness) or wall_thickness<.035 or wall_thickness>minf(size.x,size.z)*.5         or not is_finite(pane_depth) or pane_depth<=EDGE_INSET or pane_depth>=wall_thickness-EDGE_INSET         or apertures.is_empty() or apertures.size()>MAX_APERTURES:
        return null
    var ids := {}
    var by_face := {}
    var panes: Array[Dictionary] = []
    for aperture in apertures:
        if not aperture is Dictionary:
            return null
        var id: Variant = aperture.get("id")
        var kind: Variant = aperture.get("kind")
        var raw_face: Variant = aperture.get("face")
        var clear: Variant = aperture.get("rect")
        if not id is String and not id is StringName:
            return null
        if String(id).is_empty() or ids.has(String(id)) or kind not in ["window","door"]             or (not raw_face is String and not raw_face is StringName) or not clear is Rect2:
            return null
        ids[String(id)] = true
        var face := "rear" if String(raw_face)=="back" else String(raw_face)
        if face not in ["left","right","front","rear"] or not clear.is_finite()             or clear.size.x<=2.*EDGE_INSET or clear.size.y<=2.*EDGE_INSET:
            return null
        var half := size.z*.5 if face in ["left","right"] else size.x*.5
        if clear.position.x < -half or clear.end.x > half or clear.position.y < 0. or clear.end.y > size.y:
            return null
        var siblings: Array = by_face.get(face,[])
        for old: Rect2 in siblings:
            if old.intersects(clear):
                return null
        siblings.append(clear)
        by_face[face] = siblings
        if kind=="window":
            panes.append({"face":face,"clear":clear.grow(-EDGE_INSET)})
            if panes.size()>MAX_PANES:
                return null
    if panes.is_empty():
        return null
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for pane in panes:
        _emit(st,pane.face,pane.clear,size,pane_depth)
    var node := MeshInstance3D.new()
    node.name = "VerifiedInteriorGlazing"
    node.mesh = st.commit()
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    if not is_instance_valid(_material):
        _material = ShaderMaterial.new()
        _material.shader = SHADER
    node.material_override = _material
    return node

static func _emit(st: SurfaceTool, face: String, rect: Rect2, size: Vector3, depth: float) -> void:
    var normal := Vector3.BACK
    match face:
        "left": normal = Vector3.LEFT
        "right": normal = Vector3.RIGHT
        "rear": normal = Vector3.FORWARD
    var tangent := Vector3.BACK if face in ["left","right"] else Vector3.RIGHT
    var distance := (size.x*.5 if face in ["left","right"] else size.z*.5)-depth
    var center := normal*distance
    var corners: Array[Vector2] = [rect.position,Vector2(rect.position.x,rect.end.y),
        rect.end,Vector2(rect.end.x,rect.position.y)]
    for i in [0,1,2,0,2,3]:
        var v := corners[i]
        st.set_normal(normal)
        st.add_vertex(center+tangent*v.x+Vector3.UP*v.y)
