extends RefCounted
## Optional visual only. Validation caches the mesh, never a scene instance or collider.
const MODEL := "res://assets/models/buildings/bld_farmhouse_shutter_variant_v01.glb"
const SALT := 11
const TRIANGLES := 5314
const Catalog := preload("res://src/tactical/generation/rural_facade_catalog.gd")
static var checked := false
static var approved: Mesh

static func selected(seed: int, pos: Vector3, profile: String) -> bool:
    if profile!="mixed":
        return false
    # Versioned coordinate mixer over current relief/raster profile, no RNG or build order.
    var key := Catalog.choose(seed,Vector2(pos.x,pos.z),SALT)
    return key in [0,1] # two of nine stable buckets

static func apply(home: MeshInstance3D) -> void:
    if home==null or not home.has_meta("authored_farmhouse"):
        return
    if not checked:
        checked = true
        if source_available():
            var scene := ResourceLoader.load(MODEL,"PackedScene") as PackedScene
            approved = accept(scene,home.mesh)
    if approved:
        home.mesh = approved
        home.set_meta("farmhouse_shutter_variant",true)

static func source_available() -> bool:
    # Editor imports can outlive a removed raw source. Exported PCKs keep only the remapped resource.
    if OS.has_feature("editor") and not FileAccess.file_exists(MODEL):
        return false
    return ResourceLoader.exists(MODEL,"PackedScene")

static func accept(scene: PackedScene, stock: Mesh) -> Mesh:
    if not scene or not stock:
        return null
    var source := scene.instantiate()
    if source==null:
        return null
    # Never add the input scene to play; lift one identity-transform mesh with no other payload.
    var meshes := source.find_children("*","MeshInstance3D",true,false)
    var view := meshes[0] as MeshInstance3D if meshes.size()==1 else null
    var mesh: Mesh
    if view and view.name==&"Farmhouse" and source is Node3D and source.transform.is_equal_approx(Transform3D.IDENTITY) \
            and source.get_child_count()==1 and view.get_parent()==source and view.get_child_count()==0 \
            and view.transform.is_equal_approx(Transform3D.IDENTITY):
        mesh = view.mesh
    source.free()
    return mesh if valid_mesh(mesh,stock) else null

static func valid_mesh(mesh: Mesh, stock: Mesh) -> bool:
    if not mesh is ArrayMesh or mesh.get_surface_count()!=1 or not stock is ArrayMesh or stock.get_surface_count()!=1:
        return false
    if not mesh.get_aabb().position.is_equal_approx(stock.get_aabb().position) or \
            not mesh.get_aabb().size.is_equal_approx(stock.get_aabb().size):
        return false
    if mesh.surface_get_array_index_len(0)!=TRIANGLES*3:
        return false
    var a := mesh.surface_get_arrays(0)
    var b := stock.surface_get_arrays(0)
    if a[Mesh.ARRAY_VERTEX].size()!=10322 or a[Mesh.ARRAY_VERTEX].size()!=b[Mesh.ARRAY_VERTEX].size() or \
            a[Mesh.ARRAY_NORMAL].size()!=b[Mesh.ARRAY_NORMAL].size() or \
            a[Mesh.ARRAY_TEX_UV].size()!=b[Mesh.ARRAY_TEX_UV].size() or a[Mesh.ARRAY_COLOR].size()!=b[Mesh.ARRAY_COLOR].size():
        return false
    # The optimized importer may reorder vertices. Compare whole triangles instead:
    # only the eight broad-wall leaves can move; their rails can only change RGB.
    var actual := _witness(a)
    var original := _witness(b)
    return not actual.is_empty() and actual==original

static func _zone(p: Vector3,c: Color) -> int:
    if absf(c.a-.12)>.006:
        return 0
    var z:=absf(p.z)
    if z<4.0235 or z>4.1325:
        return 0
    var intervals := [[-3.5816,-3.0796],[-1.6004,-1.0984],[1.0684,1.5704],[3.0496,3.5516]] if p.z>0. \
        else [[-3.5516,-3.0496],[-1.5704,-1.0684],[1.0984,1.6004],[3.0796,3.5816]]
    var ratio_r := c.r/maxf(.001,c.g)
    var ratio_b := c.b/maxf(.001,c.g)
    var stock_paint := c.g>.175 and c.g<.265 and absf(ratio_r-.705)<.03 and absf(ratio_b-.802)<.03
    var new_paint := c.g>.17 and c.g<.312 and ratio_r>1.045 and ratio_r<1.19 and ratio_b>.81 and ratio_b<.98
    if not stock_paint and not new_paint:
        return 0
    for interval: Array in intervals:
        if z<=4.1025 and p.y>=1.0545 and p.y<=2.5455 and p.x>=interval[0]-.0005 and p.x<=interval[1]+.0005:
            return 1
        if z>=4.1035 and p.y>=1.4455 and p.y<=2.1345 and p.x>=interval[0]+.0105 and p.x<=interval[1]-.0105:
            return 2
    return 0

static func _witness(a: Array) -> Array:
    var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
    var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
    var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
    var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
    if normals.size()!=pos.size() or colors.size()!=pos.size() or uv.size()!=pos.size() or ix.size()!=TRIANGLES*3:
        return []
    var codes:=PackedInt32Array()
    var tokens:=PackedStringArray()
    for i in pos.size():
        if not pos[i].is_finite() or not normals[i].is_finite() or not uv[i].is_finite():
            return []
        var zone := _zone(pos[i],colors[i])
        codes.append(zone)
        var token := "%s;%s;%s" % [Vector3i((normals[i]*512.).round()),Vector2i((uv[i]*512.).round()),roundi(colors[i].a*255.)]
        if zone!=1:
            token += ";"+str(Vector3i((pos[i]*1000.).round()))
        if zone==0:
            token += ";"+str(Vector3i((Vector3(colors[i].r,colors[i].g,colors[i].b)*255.).round()))
        tokens.append(token)
    var facets:=PackedStringArray()
    var boards:=0
    var rails:=0
    for at in range(0,ix.size(),3):
        var i:=ix[at]
        var j:=ix[at+1]
        var k:=ix[at+2]
        if mini(i,mini(j,k))<0 or maxi(i,maxi(j,k))>=pos.size():
            return []
        if codes[i]!=codes[j] or codes[i]!=codes[k]:
            return []
        var zone:=codes[i]
        if zone==1:boards+=1
        if zone==2:rails+=1
        var tri: Array[String] = [tokens[i]+"|"+tokens[j]+"|"+tokens[k],tokens[j]+"|"+tokens[k]+"|"+tokens[i],tokens[k]+"|"+tokens[i]+"|"+tokens[j]]
        tri.sort()
        facets.append(str(zone)+":"+tri[0])
    if boards!=384 or rails!=192:
        return []
    facets.sort()
    return [boards,rails,":".join(facets).sha256_text()]
