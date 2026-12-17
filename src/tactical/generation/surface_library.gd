extends RefCounted
## Textures remain optional. Use the same path policy as visual overrides.
const ROOT := "res://assets/local_detail/surfaces/"
const COVER := {
    "temperate":["grass_ground","dry_mud_field_001","brown_mud"],
    "forest":["forest_ground_06","forest_leaves_03","dry_decay_leaves"],
    "snow":["snow_02","rocks_ground_08","muddy_tracks"],
    "desert":["sand_01","dry_mud_field_001","rocks_ground_08"],
    "coastal":["grass_ground","sand_01","gravel_ground_01"],
    "urban":["gravel_ground_01","brown_mud","grass_ground"]
}
static func texture(file: String) -> Texture2D:
    if OS.get_environment("FIELD_PORTABLE") == "1" or not ResourceLoader.exists(ROOT+file):
        return null
    return load(ROOT+file) as Texture2D

static func bind_maps(mat: ShaderMaterial, names: Array) -> bool:
    for i in names.size():
        var color := texture(names[i]+"_color.jpg")
        var packed := texture(names[i]+"_data.png")
        if not color or not packed:
            return false
        mat.set_shader_parameter("base"+str(i),color)
        mat.set_shader_parameter("data"+str(i),packed)
    mat.set_shader_parameter("mapped",true)
    return true

static func structure(node: Node3D, kind: String) -> void:
    var surfaces: Array
    match kind:
        "field_depot": surfaces = ["rusty_corrugated_iron","rusty_metal_04"]
        "field_house": surfaces = ["brick_wall_02","roof_tiles"]
        "ruin": surfaces = ["concrete_debris","damaged_plaster"]
        "rock": surfaces = ["rocks_ground_08","rocks_ground_08"]
        _: surfaces = ["plastered_wall_03","roof_tiles"]
    var mat := ShaderMaterial.new()
    mat.shader = preload("res://src/tactical/generation/masonry.gdshader")
    if not bind_maps(mat,surfaces):
        return
    mat.set_shader_parameter("mode",{"field_depot":1,"ruin":2,"rock":3}.get(kind,0))
    var parts: Array = [node] if node is MeshInstance3D else node.find_children("*","MeshInstance3D",true,false)
    for mesh in parts:
        if mesh.name in ["Masonry","Warehouse","Rubble","Inserts"] or kind=="rock":
            mesh.material_override = mat
        elif str(mesh.name).begins_with("Downtown"):
            # Preserve authored brickwork and windows. Apply grime only as damage.
            continue
