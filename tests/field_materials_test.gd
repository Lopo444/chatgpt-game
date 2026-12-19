extends SceneTree
const Landscape := preload("res://src/tactical/generation/landscape.gd")
const Binder := preload("res://src/tactical/generation/field_materials.gd")
const District := preload("res://src/tactical/generation/district.gd")
const Ground := preload("res://src/tactical/generation/field_ground.gdshader")

func _initialize() -> void:
    run.call_deferred()

func surface(sky: Node3D) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    mat.shader = Ground
    sky.ground(mat)
    return mat

func run() -> void:
    var sky := Landscape.new()
    root.add_child(sky)
    sky.climate = "temperate"
    # Cache sentinel resources rather than touching any private asset or global setting.
    var texture := GradientTexture2D.new()
    var rough := GradientTexture2D.new()
    sky.optional_art = false
    var portable := surface(sky)
    assert(portable.get_shader_parameter("pavement") == Binder.ASPHALT[0])
    assert(portable.get_shader_parameter("near_surfaces") == true)
    assert(sky.cottage_material("farm",0).get_shader_parameter("base1") == Binder.TILE[0])

    sky.optional_art = true
    for key in ["asphalt_06","brick_wall_04","Grass001","brown_mud_03","rock_08"]:
        sky.material_pairs[key] = [texture,rough]
    for key in ["brick_gravel","roof_tiles","damaged_plaster"]:
        sky.material_pairs[key] = []
    var mat := surface(sky)
    assert(mat.get_shader_parameter("pavement") == texture)
    assert(mat.get_shader_parameter("shoulder") == Binder.VERGE)
    assert(sky.terrain_material_source == "regional" and sky.road_material_source == "regional")
    var brick := sky.cottage_material("brick",0)
    assert(brick.get_shader_parameter("base0") == texture and brick.get_shader_parameter("base1") == Binder.TILE[0])

    sky.material_pairs["roof_tiles"] = [texture,rough]
    sky.material_pairs["Grass001"] = []
    sky.material_pairs["asphalt_06"] = []
    sky.preset = "performance"
    mat = surface(sky)
    assert(sky.terrain_material_source == "procedural" and sky.road_material_source == "bundled")
    assert(mat.get_shader_parameter("road_normals") == false)
    var plaster := sky.cottage_material("farm",1)
    assert(plaster.get_shader_parameter("base0") == Binder.PLASTER[0] and plaster.get_shader_parameter("base1") == texture)
    assert(plaster.get_shader_parameter("cottage_normals") == false)
    assert(not sky.keep_private_shell_layout)
    # Visual coverage feathers outward independently of the binary gameplay atlas.
    var district := District.new()
    district.extent = 32.
    district.scale = 4.
    district.raster = Image.create(256,256,false,Image.FORMAT_RGBA8)
    district.raster.fill(Color.TRANSPARENT)
    district.segment(Vector2(-12,0),Vector2(12,0),4.,"water")
    assert(district.sample(Vector3.ZERO).a == 1.)
    assert(district.sample(Vector3(0,0,2.25)).a == 0.)
    assert(district.render_water.get_pixelv(district.pixel(Vector2(0,2.25))).r > .2)
    assert(district.render_water.get_pixelv(district.pixel(Vector2(0,4.))).r == 0.)
    assert(district.water_texture().get_image().get_format() == Image.FORMAT_R8)
    sky.free()
    print("Field material routing tests passed.")
    quit()
