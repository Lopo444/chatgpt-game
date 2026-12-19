extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GEN := preload("res://src/tactical/generation/procedural_battlefield.gd")
const DISTRICT := preload("res://src/tactical/generation/district.gd")
const CROPS := preload("res://src/tactical/generation/crop_fields.gd")
var failed := false
var out := ""
var eye := Vector3.ZERO
var view_target := Vector3.ZERO

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool,note: String) -> void:
    if not ok and not failed:
        printerr(note)
        failed = true

func make_field(size: String, seed_id: int, version: int):
    var field = FIELD.instantiate()
    field.map_seed = seed_id
    field.map_size = size
    field.strategic_region_metadata = ""
    if version != GEN.DISTRICT_VERSION:
        var marks := {"version":2,"map_size":size,"seed":seed_id,"impacts":[],"holes":[],"walls":[],"removed":[],
            "district_version":version,"profile":"mixed","legacy_layout":false,"clear_routes":true}
        field.campaign = {"snapshot":{},"terrain_changes":marks,"counters":[],"blue_count":0}
    root.add_child(field)
    field.set_physics_process(false)
    field.set_process(false)
    for child in field.get_children():
        if child is CanvasLayer:
            child.hide()
    return field

func geometry_signature(field) -> Array:
    var g = field.battlefield_generator
    return [hash(g.district.roads),hash(g.district.accepted),hash(g.terrain_services.surface_vertices),
        hash(g.objective_positions)]

func check_clearance(field) -> void:
    var plan = field.battlefield_generator.district
    var width: float = plan.field_buffer_width()
    for lot in plan.accepted:
        var at: Vector2 = lot[0]
        for ring in [0.,.45,.95]:
            var r: float = (lot[1]+width)*ring
            for i in 12:
                var p := at+Vector2.from_angle(TAU*i/12.)*r
                var code: float = plan.sample(Vector3(p.x,0,p.y)).a
                check(CROPS.crop_at(code)<0,"Crop reaches an accepted home buffer")
    var varieties := {}
    for x in range(-450,451,8):
        for z in range(-450,451,8):
            var code: float = plan.sample(Vector3(x,0,z)).a
            var kind := CROPS.crop_at(code)
            if kind>=0:
                varieties[kind] = true
    if plan.battle_crop>=0:
        check(varieties.size()==1 and varieties.has(plan.battle_crop),"Some parcels ignored the battle crop")
    else:
        check(varieties.size()==3,"A legacy crop family disappeared")
    print("Farm parcels ",plan.parcel_pitch," clearance ",width," m, lots ",plan.accepted.size(),
        " terrain ms ",field.battlefield_generator.report.elapsed_ms)

func check_channels() -> void:
    var plan := DISTRICT.new()
    plan.generation_version = 4
    plan.region = GEN.Region.new()
    plan.extent = 40.
    plan.scale = 4.
    plan.raster = Image.create(320,320,false,Image.FORMAT_RGBA8)
    plan.raster.fill(Color(0,0,0,.3))
    plan.accepted.append([Vector2.ZERO,6.])
    var near := plan.pixel(Vector2.ZERO)
    var creek := plan.pixel(Vector2(2,0))
    var path := plan.pixel(Vector2(-2,0))
    plan.raster.set_pixelv(near,Color(.68,.9,.38,.3))
    plan.raster.set_pixelv(creek,Color(0.,0.,0.,1.))
    plan.raster.set_pixelv(path,Color(0.,0.,0.,.67))
    var road := plan.raster.get_pixelv(near)
    var access := plan.raster.get_pixelv(path)
    plan.set_back_crops()
    var pasture := plan.raster.get_pixelv(near)
    check(is_equal_approx(pasture.a,140./255.) and road.r==pasture.r and road.g==pasture.g and road.b==pasture.b,
        "The crop buffer repainted the road channels")
    check(plan.raster.get_pixelv(creek).a==1. and plan.raster.get_pixelv(path)==access,
        "The crop buffer repainted water or a driveway")
    check(CROPS.crop_at(plan.sample(Vector3(20,0,0)).a)==0,"The crop buffer grew past the lot")

func pick_eye(field, prior_plan) -> void:
    var plan = field.battlefield_generator.district
    var score := INF
    for lot in plan.accepted:
        var center: Vector2 = lot[0]
        for i in 16:
            var axis := Vector2.from_angle(TAU*i/16.)
            var plant: Vector2 = center+axis*(lot[1]+7.)
            var outside: Vector2 = center+axis*(lot[1]+24.)
            var mark: Color = prior_plan.sample(Vector3(plant.x,0,plant.y))
            if CROPS.crop_at(mark.a)<0 or not plan.clear(outside,1.5) or mark.r>.12:
                continue
            if not plan.clear(plant,1.) or center.length()>240.:
                continue
            var edge: Vector2 = center+axis*(lot[1]+17.)
            var has_new_crop := CROPS.crop_at(plan.sample(Vector3(edge.x,0,edge.y)).a)>=0
            var candidate := center.length()+(0. if has_new_crop else 1000.)
            if candidate>=score:
                continue
            score = candidate
            eye = Vector3(outside.x,field.terrain_height_at(Vector3(outside.x,0,outside.y))+3.0,outside.y)
            view_target = Vector3(center.x,field.terrain_height_at(Vector3(center.x,0,center.y))+1.6,center.y)
    check(score<INF,"No comparable yard-side camera")

func capture(field, tag: String) -> void:
    var cam: Camera3D = field.camera
    cam.position = Vector3(-134,247,195)
    cam.look_at(Vector3.ZERO)
    for i in 14:
        await RenderingServer.frame_post_draw
    save_shot(tag+"_overhead")
    if eye!=Vector3.ZERO:
        cam.position = eye
        cam.look_at(view_target)
        for i in 18:
            await RenderingServer.frame_post_draw
        save_shot(tag+"_yard")

func save_shot(key: String) -> void:
    var im := root.get_texture().get_image()
    check(im.save_png(out.path_join(key+".png"))==OK,"Couldn't save "+key)
    im.resize(800,450,Image.INTERPOLATE_LANCZOS)
    im.save_png(out.path_join(key+"_small.png"))

func run() -> void:
    check_channels()
    var rendered := DisplayServer.get_name()!="headless" and "--capture-fields" in OS.get_cmdline_user_args()
    if rendered:
        root.borderless = true
        root.size = Vector2i(1920,1080)
        out = OS.get_environment("MERIDIAN_CAPTURES")
        if out.is_empty():
            out = ProjectSettings.globalize_path("user://farm_parcels")
        DirAccess.make_dir_recursive_absolute(out)
    var prior = make_field("local",442217,3)
    var shape := geometry_signature(prior)
    var old_plan = prior.battlefield_generator.district
    var old_pitch: Vector2 = old_plan.parcel_pitch
    var old_lots: int = old_plan.accepted.size()
    prior.free()
    await process_frame
    var current = make_field("local",442217,GEN.DISTRICT_VERSION)
    var plan = current.battlefield_generator.district
    check(geometry_signature(current)==shape,"Existing road, house, objective or collision shape shifted")
    check(plan.accepted.size()==old_lots and plan.parcel_pitch.x>=old_pitch.x*1.33 and plan.parcel_pitch.y>=old_pitch.y*1.33,
        "Local fields did not gain planned area")
    check_clearance(current)
    if rendered:
        pick_eye(current,old_plan)
        await capture(current,"after")
    old_plan = null
    plan = null
    current.free()
    await process_frame
    var repeat = make_field("local",442217,GEN.DISTRICT_VERSION)
    check(geometry_signature(repeat)==shape,"Repeated seed shifted geometry")
    check_clearance(repeat)
    repeat.free()
    if rendered:
        var before = make_field("local",442217,3)
        await capture(before,"before")
        before.free()
        for i in 4:
            await RenderingServer.frame_post_draw
    print("Farm parcel tests ", "failed" if failed else "passed.")
    quit(int(failed))
