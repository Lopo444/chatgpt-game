extends RefCounted
## Small redistributable baseline. Optional high-detail pairs are supplied per surface.
const ROOT := "res://assets/textures/field_materials/"
const MASONRY := preload("res://src/tactical/generation/masonry.gdshader")
const PLASTER := [preload(ROOT+"plaster_color.jpg"),preload(ROOT+"plaster_data.png")]
const BRICK := [preload(ROOT+"brick_color.jpg"),preload(ROOT+"brick_data.png")]
const TILE := [preload(ROOT+"clay_tile_color.jpg"),preload(ROOT+"clay_tile_data.png")]
const ASPHALT := [preload(ROOT+"asphalt_color.jpg"),preload(ROOT+"asphalt_data.png")]
const VERGE := preload(ROOT+"verge_color.jpg")
const UPPER_BANK := preload(ROOT+"upper_bank_color.jpg")
const LOWER_BANK := preload(ROOT+"lower_bank_color.jpg")

static func bind_roads(mat: ShaderMaterial, asphalt: Array, verge: Array, normals: bool) -> void:
    var road := ASPHALT if asphalt.is_empty() else asphalt
    mat.set_shader_parameter("pavement",road[0])
    mat.set_shader_parameter("shoulder",VERGE if verge.is_empty() else verge[0])
    mat.set_shader_parameter("road_surfaces",true)
    mat.set_shader_parameter("road_normals",normals)
    if normals:
        mat.set_shader_parameter("paving_data",road[1])
        mat.set_shader_parameter("upper_bank",UPPER_BANK)
        mat.set_shader_parameter("lower_bank",LOWER_BANK)

static func cottage(style: int, kind: String, wall: Array, roof: Array, normals: bool) -> ShaderMaterial:
    var brick := kind=="brick"
    var wall_pair := (BRICK if brick else PLASTER) if wall.is_empty() else wall
    var roof_pair := TILE if roof.is_empty() else roof
    var mat := ShaderMaterial.new()
    mat.shader = MASONRY
    mat.set_shader_parameter("mode",4)
    mat.set_shader_parameter("regional",true)
    mat.set_shader_parameter("modern_cottage",true)
    mat.set_shader_parameter("cottage_normals",normals)
    mat.set_shader_parameter("base0",wall_pair[0])
    mat.set_shader_parameter("base1",roof_pair[0])
    if normals:
        mat.set_shader_parameter("data0",wall_pair[1])
        mat.set_shader_parameter("data1",roof_pair[1])
    mat.set_shader_parameter("wall_scale",1.5 if brick else 1.1)
    mat.set_shader_parameter("slate_roof",style==1 or style==3)
    return mat
