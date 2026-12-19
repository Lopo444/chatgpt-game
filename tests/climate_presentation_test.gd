extends SceneTree
## Exercise optical presentation through the playable tactical scene.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const SKY_SHADER := preload("res://src/tactical/generation/field_sky.gdshader")
var failed := false
var capture_label := ""

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)

func run() -> void:
    var renderer := RenderingServer.get_current_rendering_method()
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--climate-capture="):
            capture_label = arg.get_slice("=",1).validate_filename()
    var palettes := {}
    var upgraded := not "--field-climate-off" in OS.get_cmdline_user_args()
    for biome in ["temperate","desert","snow"]:
        var field = FIELD.instantiate()
        field.map_size = "small"
        field.map_seed = 56054
        field.map_biome = biome
        field.strategic_region_metadata = ""
        root.add_child(field)
        field.set_process(false)
        field.set_physics_process(false)
        field.hud.hide()
        field.objectives.hide()
        var landscape = field.battlefield_generator.landscape
        check(landscape.climate==biome,"%s biome must not inherit demo metadata" % biome)
        var sky_material: Material = landscape.atmosphere.sky.sky_material
        var terrain := field.battlefield_generator.root.get_node("HeightfieldTerrain/TerrainVisual") as MeshInstance3D
        var material := terrain.material_override as ShaderMaterial
        var expected := (1 if landscape.snow>0. else (2 if biome=="desert" else 0)) if upgraded else 0
        check(material != null,"%s has a ground shader" % biome)
        if material:
            check(material.get_shader_parameter("climate_surface")==expected,"%s climate selection" % biome)
            if expected>0:
                check(material.get_shader_parameter("climate_scans")== (landscape.preset!="performance"),"%s near scan quality gate" % biome)
        if not upgraded:
            check(not sky_material is ShaderMaterial,"%s preserves baseline sky" % biome)
        elif landscape.preset=="performance":
            check(sky_material is ProceduralSkyMaterial,"%s uses Performance sky" % biome)
            if sky_material is ProceduralSkyMaterial:
                palettes[biome] = sky_material.sky_top_color
        else:
            check(sky_material is ShaderMaterial,"%s uses climate sky shader" % biome)
            if sky_material is ShaderMaterial:
                check(sky_material.shader==SKY_SHADER,"%s uses the field sky resource" % biome)
                palettes[biome] = sky_material.get_shader_parameter("zenith")
        if "--weather=clear" in OS.get_cmdline_user_args():
            check(landscape.sky_state=="clear" and is_equal_approx(landscape.extinction,.00088),"%s clear sky does not alter detection inputs" % biome)
        if not capture_label.is_empty() and DisplayServer.get_name()!="headless":
            var eye := Vector3(-8.,0.,15.)
            eye.y = field.terrain_services.surface_height(eye)+1.72
            field.camera.global_position = eye
            field.camera.look_at(eye+Vector3(.17,.026,-1.))
            for i in 18:
                await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            check(image.save_png("user://climate_%s_%s.png" % [capture_label,biome])==OK,"%s captures" % biome)
        print("Climate %s: weather=%s preset=%s renderer=%s" % [biome,landscape.sky_state,landscape.preset,renderer])
        field.free()
    if upgraded and "--weather=clear" in OS.get_cmdline_user_args() and palettes.size()==3:
        check(palettes.temperate!=palettes.desert and palettes.temperate!=palettes.snow and palettes.desert!=palettes.snow,
            "the clear-sky palettes must differ between climates")
    if not failed:
        print("Climate presentation checks passed.")
    quit(int(failed))
