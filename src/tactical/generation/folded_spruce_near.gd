extends RefCounted
## Development-only near spruce art. The generator retains all LOD and placement.
const SOURCE := "res://assets/models/terrain/ter_spruce_mature_folded_v01.glb"
const FLAG := "--spruce-near-folded"
const META := &"folded_spruce_near"
static var template: ArrayMesh
static var attempted := false
static var prepare_usec := 0
static var atlas_payload_bytes := 0

static func allowed(requested: bool,biome: String,preset: String,snow: float,portable: bool) -> bool:
    return requested and portable and biome=="temperate" and preset!="performance" and snow<.1

static func resolve(stock: Mesh) -> Mesh:
    if attempted:
        return template
    attempted=true
    var start := Time.get_ticks_usec()
    template=_build(stock)
    prepare_usec=Time.get_ticks_usec()-start
    return template

static func _build(stock: Mesh) -> ArrayMesh:
    if not stock is ArrayMesh or stock.get_surface_count()!=2:
        return null
    if ((OS.has_feature("editor") and not FileAccess.file_exists(SOURCE))
            or not ResourceLoader.exists(SOURCE,"PackedScene")):
        return null
    var scene := load(SOURCE) as PackedScene
    if not scene:
        return null
    var asset := scene.instantiate() as Node3D
    if not asset:
        return null
    var meshes := asset.find_children("*","MeshInstance3D",true,false)
    if asset is MeshInstance3D:
        meshes.push_front(asset)
    if meshes.size()!=1 or asset is CollisionObject3D             or not asset.find_children("*","CollisionObject3D",true,false).is_empty():
        asset.free()
        return null
    var node := meshes.front() as MeshInstance3D
    var model := node.mesh as ArrayMesh
    if (node.name!="MatureSpruce" or not node.transform.is_equal_approx(Transform3D.IDENTITY)
            or not asset.transform.is_equal_approx(Transform3D.IDENTITY)
            or not model or model.get_surface_count()!=2
            or model.get_aabb().position.distance_to(stock.get_aabb().position)>.002
            or model.get_aabb().end.distance_to(stock.get_aabb().end)>.002):
        asset.free()
        return null
    var built := _assemble(stock as ArrayMesh,model)
    asset.free()
    return built

static func _needle(mesh: ArrayMesh) -> int:
    for i in mesh.get_surface_count():
        var mat := mesh.surface_get_material(i) as StandardMaterial3D
        if (mat and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
                and absf(mat.alpha_scissor_threshold-.36)<.0001
                and mesh.surface_get_array_index_len(i)==672*3):
            return i
    return -1

static func _assemble(stock: ArrayMesh,folded: ArrayMesh) -> ArrayMesh:
    var old_needle := _needle(stock)
    var new_needle := _needle(folded)
    if (old_needle<0 or new_needle<0
            or folded.surface_get_array_index_len(1-new_needle)!=248*3
            or stock.surface_get_array_index_len(1-old_needle)!=248*3):
        return null
    var material := stock.surface_get_material(old_needle) as StandardMaterial3D
    var candidate := folded.surface_get_material(new_needle) as StandardMaterial3D
    var image := _rgba(candidate.albedo_texture)
    var original := _rgba(material.albedo_texture)
    if not image or not original or not _same_alpha(original,image):
        return null
    if not image.has_mipmaps() and image.generate_mipmaps()!=OK:
        return null
    var paint := material.duplicate() as StandardMaterial3D
    paint.albedo_texture = ImageTexture.create_from_image(image)
    var data := folded.surface_get_arrays(new_needle)
    if not data[Mesh.ARRAY_TEX_UV] or not data[Mesh.ARRAY_NORMAL]:
        return null
    var mesh := ArrayMesh.new()
    for i in stock.get_surface_count():
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data if i==old_needle else stock.surface_get_arrays(i))
        mesh.surface_set_material(i,paint if i==old_needle else stock.surface_get_material(i))
    mesh.set_meta(META,true)
    atlas_payload_bytes=image.get_data().size()
    return mesh

static func _rgba(texture: Texture2D) -> Image:
    if not texture or texture.get_width()!=1024 or texture.get_height()!=1024:
        return null
    var image := texture.get_image()
    if not image or image.is_empty():
        return null
    image=image.duplicate() as Image
    if image.is_compressed() and image.decompress()!=OK:
        return null
    image.convert(Image.FORMAT_RGBA8)
    return image

static func _same_alpha(a: Image,b: Image) -> bool:
    var left := a.get_data()
    var right := b.get_data()
    for i in range(3,1024*1024*4,4):
        if left[i]!=right[i]:
            return false
    return true
