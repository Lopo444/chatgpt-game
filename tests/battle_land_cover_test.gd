extends SceneTree
const SCENE := preload("res://scenes/tactical/rts_demo.tscn")
const GEN := preload("res://src/tactical/generation/procedural_battlefield.gd")
const CROPS := preload("res://src/tactical/generation/crop_fields.gd")
const LABELS := ["wheat","corn","sunflower"]
var failed := false
var output := ""
var fixed_eye := Vector3.ZERO
var fixed_target := Vector3.ZERO

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, label: String) -> void:
    if not ok and not failed:
        printerr(label)
        failed = true

func make_field(seed_id: int, version: int):
    var field = SCENE.instantiate()
    field.map_size = "local"
    field.map_seed = seed_id
    field.strategic_region_metadata = ""
    if version!=GEN.DISTRICT_VERSION:
        var legacy := {"version":2,"map_size":"local","seed":seed_id,"impacts":[],"holes":[],"walls":[],
            "removed":[],"district_version":version,"profile":"mixed","legacy_layout":false,"clear_routes":true}
        field.campaign = {"snapshot":{},"terrain_changes":legacy,"counters":[],"blue_count":0}
    root.add_child(field)
    field.set_physics_process(false)
    field.set_process(false)
    for child in field.get_children():
        if child is CanvasLayer:
            child.hide()
    return field

func compare_region(field) -> Array:
    var g = field.battlefield_generator
    return [hash(g.district.roads),hash(g.district.accepted),hash(g.terrain_services.surface_vertices),
        hash(g.objective_positions)]

func validate(field, rendered: bool) -> int:
    var g = field.battlefield_generator
    var d = g.district
    var crop: int = d.battle_crop
    check(crop in range(3),"No crop profile was selected")
    var material: ShaderMaterial = g.root.get_node("HeightfieldTerrain/TerrainVisual").material_override
    var soil: Texture2D = material.get_shader_parameter("farm_albedo")
    check(soil.resource_path==g.landscape.CROP_SOILS[crop][0],"Crop soil does not match its plants")
    check(material.get_shader_parameter("battle_crop")==crop,"Ground did not receive the discrete crop profile")
    check(is_equal_approx(material.get_shader_parameter("crop_row_spacing"),CROPS.ROW_SPACING[crop]),
        "Painted crop row pitch does not match 3D crops")
    var seen: Dictionary = {}
    var grass: Color = d.sample(Vector3(d.accepted[0][0].x,0,d.accepted[0][0].y))
    check(is_equal_approx(grass.a,140./255.),"House lawn does not use the regional grass code")
    for x in range(-490,491,6):
        for z in range(-490,491,6):
            var value := CROPS.crop_at(d.sample(Vector3(x,0,z)).a)
            if value>=0:
                seen[value] = true
    check(seen.size()==1 and seen.has(crop),"Multiple crop types leaked into one battle")
    if rendered:
        var cover = g.ground_cover
        var phase := CROPS.stage(crop,g.crop_month)
        for k in 3:
            var should_grow := k==crop and phase in [CROPS.Stage.YOUNG,CROPS.Stage.MATURE]
            check((cover.crop_meshes[k]!=null)==should_grow and (cover.crop_far_meshes[k]!=null)==should_grow,
                "Off-profile or off-season crop mesh was built")
    print("Land cover seed=",g.seed_value," crop=",LABELS[crop]," soil=",soil.resource_path," lots=",d.accepted.size())
    return crop

func choose_yard(field) -> void:
    var d = field.battlefield_generator.district
    if d.accepted.is_empty():
        return
    var best := INF
    for lot in d.accepted:
        var center: Vector2 = lot[0]
        for i in 12:
            var axis := Vector2.from_angle(float(i)*TAU/12.)
            var at: Vector2 = center+axis*(lot[1]+10.)
            var mark: Color = d.sample(Vector3(at.x,0,at.y))
            var score := center.length()+100. if mark.r>.08 else center.length()
            if score>=best or absf(mark.a-.55)>.009:
                continue
            best = score
            fixed_eye = Vector3(at.x,field.terrain_height_at(Vector3(at.x,0,at.y))+1.82,at.y)
            fixed_target = Vector3(center.x,field.terrain_height_at(Vector3(center.x,0,center.y))+1.18,center.y)

func choose_crop_view(field, kind: int) -> void:
    fixed_eye = Vector3.ZERO
    var d = field.battlefield_generator.district
    var score := INF
    for x in range(-420,421,12):
        for z in range(-420,421,12):
            var p := Vector3(x,0,z)
            if p.length_squared()>=score:
                continue
            if [p,p+Vector3(0,0,-9),p+Vector3(4,0,-7),p+Vector3(-4,0,-7)].any(
                func(q): return CROPS.crop_at(d.sample(q).a)!=kind or d.sample(q).r>.075):
                continue
            score = p.length_squared()
            fixed_eye = p+Vector3.UP*(field.terrain_height_at(p)+1.81)
            fixed_target = fixed_eye+Vector3(.12,-.16,-1.)*18.

func save_shot(field, file: String, overhead: bool) -> void:
    var camera: Camera3D = field.camera
    if overhead:
        camera.position = Vector3(-134.,230.,195.)
        camera.look_at(Vector3.ZERO)
    elif fixed_eye!=Vector3.ZERO:
        camera.position = fixed_eye
        camera.look_at(fixed_target)
    else:
        return
    for i in 20:
        await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    check(frame.save_png(output.path_join(file+".png"))==OK,"Image capture failed")
    frame.resize(800,450,Image.INTERPOLATE_LANCZOS)
    frame.save_png(output.path_join(file+"_small.png"))

func run() -> void:
    var rendered := DisplayServer.get_name()!="headless"
    var capture := rendered and "--capture-cover" in OS.get_cmdline_user_args()
    if capture:
        root.borderless = true
        root.size = Vector2i(1920,1080)
        output = OS.get_environment("MERIDIAN_CAPTURES")
        if output.is_empty():
            output = ProjectSettings.globalize_path("user://cohesive_land_cover")
        DirAccess.make_dir_recursive_absolute(output)
    var profiles := {}
    var yard_eye := Vector3.ZERO
    var yard_target := Vector3.ZERO
    for seed_id in [442219,442217,442218]:
        var field = make_field(seed_id,GEN.DISTRICT_VERSION)
        var kind := validate(field,rendered)
        profiles[kind] = true
        if seed_id==442219:
            if capture:
                choose_yard(field)
                yard_eye = fixed_eye
                yard_target = fixed_target
                await save_shot(field,"new_yard",false)
        if capture:
            await save_shot(field,"new_"+LABELS[kind],true)
            choose_crop_view(field,kind)
            await save_shot(field,"ground_"+LABELS[kind],false)
        elif rendered:
            await RenderingServer.frame_post_draw
        field.free()
        await process_frame
    check(profiles.size()==3,"Different seeds did not exercise all soil/crop families")
    # This was the v4-to-v5 land-cover invariant, not a promise that
    # deliberately versioned newer settlement geometry never changes.
    var cover_update = make_field(442219,5)
    var prior = make_field(442219,4)
    check(compare_region(prior)==compare_region(cover_update),"The historical v5 land-cover update moved district geometry")
    cover_update.free()
    if capture:
        fixed_eye = yard_eye
        fixed_target = yard_target
        await save_shot(prior,"old_yard",false)
        await save_shot(prior,"old_battle",true)
    elif rendered:
        await RenderingServer.frame_post_draw
    prior.free()
    for i in 4:
        if rendered:
            await RenderingServer.frame_post_draw
        else:
            await process_frame
    print("Battle land cover tests ", "failed" if failed else "passed.")
    quit(int(failed))
