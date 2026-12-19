extends RefCounted
## Cosmetic alternate for explicitly generated portable timber barn lots.
const SOURCE := "res://assets/models/buildings/bld_implement_shed_v01.glb"
const SHADER := preload("res://src/tactical/generation/implement_shed.gdshader")
const TEMPLATE_DIMENSIONS := Vector3(10.14,5.504,8.20)
const MIN_WIDTH := 7.5
static var shared_mesh: Mesh
static var shared_atlas: Texture2D

static func eligible(size: Vector3) -> bool:
    return size.x>=MIN_WIDTH-.0001 and size.x>=size.z*.9-.0001 and size.x<=13.0001         and size.y>=4.5999 and size.y<=7.2001 and size.z>=5.6999 and size.z<=10.5001

static func selected(seed_value: int, position: Vector2, size: Vector3) -> bool:
    if not eligible(size):
        return false
    var lot := Vector2i(roundi(position.x*4.),roundi(position.y*4.))
    return posmod(hash([&"implement-shed:v1", seed_value, lot]),2)==0

static func _load_template() -> void:
    if shared_mesh or not ResourceLoader.exists(SOURCE,"PackedScene"):
        return
    var asset := load(SOURCE) as PackedScene
    if not asset:
        return
    var root := asset.instantiate()
    var part := root.find_child("ImplementShed",true,false) as MeshInstance3D
    if part and part.mesh and part.mesh.get_surface_count()==1             and part.transform.is_equal_approx(Transform3D.IDENTITY):
        var material := part.mesh.surface_get_material(0) as StandardMaterial3D
        if material and material.albedo_texture:
            var tex := material.albedo_texture
            var image := tex.get_image()
            if image and not image.has_mipmaps() and image.generate_mipmaps()==OK:
                tex = ImageTexture.create_from_image(image)
            shared_atlas = tex
            shared_mesh = part.mesh
    root.free()

static func make(size: Vector3) -> MeshInstance3D:
    if not eligible(size):
        return null
    _load_template()
    if not shared_mesh:
        return null
    var shell := MeshInstance3D.new()
    shell.name = "ImplementShedExterior"
    shell.mesh = shared_mesh
    shell.set_meta("authored_barn",true)
    shell.set_meta("implement_shed",true)
    shell.scale = size/TEMPLATE_DIMENSIONS
    var paint := ShaderMaterial.new()
    paint.shader = SHADER
    paint.set_shader_parameter("shed_atlas",shared_atlas)
    shell.material_override = paint
    return shell
