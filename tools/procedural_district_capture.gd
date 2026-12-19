extends SceneTree
## Comparison: hold seed, weather and camera anchor fixed while swapping procedural plan versions.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GEN := preload("res://src/tactical/generation/procedural_battlefield.gd")
var out := ""
var field

func _initialize() -> void:
    run.call_deferred()

func capture(tag: String) -> void:
    for _i in 13:
        await RenderingServer.frame_post_draw
    var pic := root.get_texture().get_image()
    var path := out.path_join(tag)
    assert(pic.save_png(path+".png")==OK)
    pic.resize(800,450,Image.INTERPOLATE_LANCZOS)
    assert(pic.save_png(path+"_small.png")==OK)

func shot_set(climate: String, seed_id: int, version: int, stage: String, map_size: String) -> void:
    field = FIELD.instantiate()
    field.map_seed = seed_id
    field.map_size = map_size
    field.map_biome = climate
    field.strategic_region_metadata = ""
    if version != GEN.DISTRICT_VERSION:
        var profile := climate if climate in ["forest","snow","urban","desert"] else "mixed"
        var marks := {"version":2,"map_size":map_size,"seed":seed_id,"impacts":[],"holes":[],"walls":[],"removed":[],
            "district_version":version,"profile":profile,"legacy_layout":false,"clear_routes":true}
        field.campaign = {"snapshot":{},"terrain_changes":marks,"counters":[],"blue_count":0}
    root.add_child(field)
    field.set_physics_process(false)
    field.set_process(false)
    for child in field.get_children():
        if child is CanvasLayer:
            child.hide()
    var district = field.battlefield_generator.district
    var extent: float = field.battlefield_generator.half_extent
    var target := Vector3.ZERO
    target.y = field.terrain_height_at(target)
    field.camera.position = target+Vector3(-.22,.61,.53)*extent
    field.camera.look_at(target)
    print("PROCEDURAL ",stage," ",climate," seed=",seed_id," version=",field.battlefield_generator.district_version,
        " style=",district.layout_style," fingerprint=",hash([district.roads,district.accepted]),
        " homes=",district.accepted.size()," road_segments=",district.roads.size(),
        " generation_ms=",field.battlefield_generator.report.elapsed_ms)
    await capture(stage+"_"+climate+"_"+str(seed_id)+"_overhead")
    var route: Dictionary = district.roads[0]
    var best := INF
    for item in district.roads:
        var p: Vector2 = item.a.lerp(item.b,.5)
        if p.length()<best and item.w>=6.:
            best = p.length()
            route = item
    var p: Vector2 = route.a.lerp(route.b,.5)
    var ahead: Vector2 = route.a.direction_to(route.b)
    if ahead.y>0.:
        ahead = -ahead
    var eye := Vector3(p.x,0.,p.y)
    eye.y = field.terrain_height_at(eye)+1.68
    field.camera.position = eye
    field.camera.look_at(eye+Vector3(ahead.x,-.08,ahead.y)*24.)
    await capture(stage+"_"+climate+"_"+str(seed_id)+"_street")
    field.free()
    await process_frame

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    out = OS.get_environment("MERIDIAN_CAPTURES")
    if out.is_empty():
        out = ProjectSettings.globalize_path("user://procedural_captures")
    DirAccess.make_dir_recursive_absolute(out)
    var args := OS.get_cmdline_user_args()
    if "--procedural-extended" in args:
        for spec in [["desert",38001],["snow",64402],["urban",86277]]:
            await shot_set(spec[0],spec[1],GEN.DISTRICT_VERSION,"current","local")
    else:
        for spec in [["temperate",442217],["forest",64402],["temperate",442218]]:
            await shot_set(spec[0],spec[1],2,"v2","local")
            await shot_set(spec[0],spec[1],GEN.DISTRICT_VERSION,"v3","local")
    print("Procedural comparisons complete.")
    quit()
