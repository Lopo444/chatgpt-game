extends "res://tests/battle_land_cover_test.gd"
## Verify a display option does not touch real generated Quick terrain or routes.
const WITNESS := "user://crop_verge_visual_only_v1.json"
const FLAG := "--crop-verge-blend"

func run() -> void:
    var args := OS.get_cmdline_user_args()
    var enabled := FLAG in args
    var performance := "--quality=performance" in args
    var signature := []
    for seed: int in [442219,442217,442218]:
        var field = make_field(seed,GEN.DISTRICT_VERSION)
        var gen = field.battlefield_generator
        var mesh := field.find_child("TerrainVisual",true,false) as MeshInstance3D
        var surface := mesh.material_override as ShaderMaterial if mesh else null
        check(surface!=null,"The real generated field must have an atlas shader.")
        if surface:
            check((surface.get_shader_parameter("crop_verge_blend")==true)==(enabled and not performance),
                "Generated terrain only enables crop verge when explicitly requested outside Performance.")
        var route: Array[Vector3] = field.navigation.route(Vector3(-18.,0.,-10.),Vector3(18.,0.,12.),"infantry")
        check(route.size()>1,"Targeted route must produce a usable control path.")
        var route_tiles := []
        for point in route:
            route_tiles.append([snappedf(point.x,.01),snappedf(point.z,.01)])
        signature.append([seed,gen.district.battle_crop,hash(gen.district.raster.get_data()),compare_region(field),route_tiles])
        field.free()
    if not performance:
        var expected := JSON.stringify(signature)
        if enabled:
            check(FileAccess.file_exists(WITNESS) and FileAccess.get_file_as_string(WITNESS)==expected,
                "Crop identities, land raster, region and real route must match the default run.")
        else:
            var output_file := FileAccess.open(WITNESS,FileAccess.WRITE)
            check(output_file!=null,"A disposable user-data directory is required for the baseline.")
            if output_file:
                output_file.store_string(expected)
                output_file.close()
    print("Crop verge surface binding: flag=",enabled," performance=",performance," failures=",int(failed))
    quit(int(failed))
