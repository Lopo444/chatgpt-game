extends RefCounted
## A single optional tall window insert. Existing aperture, sill and building body stay in place.
const MODEL := "res://assets/models/buildings/bld_estate_tall_casement_v01.glb"
const FRAME_LANE := .163
const PANE_LANE := .225
const MAX_TRIANGLES := 72
static var checked := false
static var approved: Mesh

static func source_available() -> bool:
    if OS.has_feature("editor") and not FileAccess.file_exists(MODEL):
        return false
    return ResourceLoader.exists(MODEL,"PackedScene")

static func part() -> Mesh:
    if not checked:
        checked = true
        if source_available():
            var scene := ResourceLoader.load(MODEL,"PackedScene") as PackedScene
            if scene:
                var root := scene.instantiate() as Node3D
                if root:
                    if root.get_child_count()==1 and root.transform.is_equal_approx(Transform3D.IDENTITY):
                        var child := root.get_node_or_null("EstateTallCasement") as MeshInstance3D
                        if child and child.get_child_count()==0 and child.transform.is_equal_approx(Transform3D.IDENTITY) and valid_mesh(child.mesh):
                            approved = child.mesh
                    root.free()
    return approved

static func valid_mesh(mesh: Mesh) -> bool:
    if not mesh is ArrayMesh or mesh.get_surface_count()!=1:
        return false
    var bounds := mesh.get_aabb()
    if bounds.position.distance_to(Vector3(-.75,.80,3.799))>.0015 or bounds.end.distance_to(Vector3(.75,2.907,4.13))>.0015:
        return false
    var a:=mesh.surface_get_arrays(0)
    if a.size()!=Mesh.ARRAY_MAX or not a[Mesh.ARRAY_VERTEX] is PackedVector3Array or \
            not a[Mesh.ARRAY_NORMAL] is PackedVector3Array or not a[Mesh.ARRAY_TEX_UV] is PackedVector2Array or \
            not a[Mesh.ARRAY_COLOR] is PackedColorArray or not a[Mesh.ARRAY_INDEX] is PackedInt32Array:
        return false
    var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
    var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
    var c:PackedColorArray=a[Mesh.ARRAY_COLOR]
    var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
    if p.size()!=n.size() or p.size()!=uv.size() or p.size()!=c.size() or ix.size()!=MAX_TRIANGLES*3:
        return false
    var codes:=PackedInt32Array()
    for i in p.size():
        if not p[i].is_finite() or not n[i].is_finite() or not uv[i].is_finite() or not is_finite(c[i].a):
            return false
        if absf(c[i].a-FRAME_LANE)<.004:
            if uv[i].x<.511 or uv[i].x>.738 or uv[i].y<.059 or uv[i].y>.941:
                return false
            codes.append(1)
        elif absf(c[i].a-PANE_LANE)<.005:
            codes.append(2)
        else:
            return false
    var pane_tris:=0
    var frame_tris:=0
    for t in range(0,ix.size(),3):
        var a0:=ix[t]
        var b0:=ix[t+1]
        var c0:=ix[t+2]
        if mini(a0,mini(b0,c0))<0 or maxi(a0,maxi(b0,c0))>=p.size():
            return false
        if codes[a0]!=codes[b0] or codes[a0]!=codes[c0]:
            return false
        if codes[a0]==2:
            pane_tris+=1
        else:
            frame_tris+=1
    return pane_tris==8 and frame_tris==64
