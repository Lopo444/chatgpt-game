extends RefCounted
const ROOT := "res://assets/local_detail/arms/"
static var library: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/weapon_families.json"))
static var paints := {}

static func surface(kind: String, color: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    var profile: Array = library.materials[kind]
    m.albedo_color = color
    m.metallic = profile[0]
    m.roughness = profile[1]
    return m

static func material(key: String, tint: bool) -> StandardMaterial3D:
    var id := key+str(tint)
    if paints.has(id):
        return paints[id]
    var fabric := key.ends_with("_D")
    var base := ROOT+key.trim_suffix("_D")
    var mat := surface("polymer" if fabric else "anodized",Color.WHITE)
    if key=="Glass" or key=="Window":
        mat = surface("glass",Color(.16,.35,.38,.15 if key=="Glass" else .45))
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    elif ResourceLoader.exists(base+"_color.jpg"):
        mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        mat.albedo_texture = load(base+"_color.jpg")
        mat.normal_enabled = true
        mat.normal_texture = load(base+"_normal.png")
        mat.normal_scale = .66 if fabric else .87
        if not fabric:
            var orm: Texture2D = load(base+"_orm.png")
            mat.metallic = .94
            mat.metallic_texture = orm
            mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
            mat.roughness = 1.
            mat.roughness_texture = orm
            mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
            mat.ao_enabled = true
            mat.ao_texture = orm
            mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
        if tint:
            mat.albedo_color = Color(1.,.88,.72)
    if key.begins_with("92X"):
        mat.albedo_color = Color(.83,.84,.85)
    if key=="Hand_D":
        mat.albedo_color = Color(.28,.255,.215)
        mat.roughness = .86
    paints[id] = mat
    return mat

static func populate(parent: Node3D, key: String, parts: Dictionary, config: Dictionary) -> void:
    var scene: Node3D = load(ROOT+key+".glb").instantiate()
    parent.add_child(scene)
    for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
        var part: String = node.name.trim_prefix("FP_")
        parts[part] = node
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if key=="rifle":
            if part in ["Optic","GlassLens","FrontSight","Laser","AngledForegrip"]:
                node.visible = part in config.kit
            if part in ["Suppressor","Crown"]:
                node.visible = part==config.barrel
            if part in ["Stock","Handguard"]:
                node.visible = part in [config.stock,config.handguard]
        for i in node.mesh.get_surface_count():
            var source: Material = node.mesh.surface_get_material(i)
            var warm: bool = config.finish=="sand" and part in ["Handguard","Stock","Laser","Grip"]
            node.set_surface_override_material(i,material(source.resource_name,warm))
