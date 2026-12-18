extends "res://tools/phase6d_capture.gd"

func shot(key: String, count := 6) -> void:
    for i in count:
        await RenderingServer.frame_post_draw
    var g = f.battlefield_generator
    var cover = g.ground_cover
    if cover:
        print("Detail ",g.biome," ",g.landscape.sky_state," ",g.landscape.sun_hour," plants ",cover.plants.size()," tiles ",cover.grid.size()," hedges ",cover.stand_count)
    var pic := root.get_texture().get_image()
    var path := "res://tools/reports/"+"land_"+key
    print("Shot ",key," ",pic.save_png(path+".png"))
    pic.resize(704,396,Image.INTERPOLATE_LANCZOS)
    pic.save_png(path+"_small.png")

func level(region: String, number: int, preset: String) -> void:
    if f:
        f.free()
    f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    f.map_size = preset
    f.map_seed = number
    f.map_biome = region
    if region!="temperate":
        f.strategic_region_metadata = ""
    root.add_child(f)
    f.set_physics_process(false)
    f.set_process(false)
    f.paused = false
    for child in f.get_children():
        if child is CanvasLayer:
            child.hide()

func camera(eye: Vector3, target: Vector3) -> void:
    f.camera.position = eye
    f.camera.look_at(target)

func compare(tag: String) -> void:
    level("temperate",442217,"sector")
    var lot = f.obstacles.filter(func(x):return x.has("garrison"))[0]
    var p: Vector3 = lot.position
    var axis: Vector3 = lot.node.basis.z
    var eye: Vector3 = p+axis*(lot.radius+9.)+lot.node.basis.x*4.
    eye.y = f.terrain_height_at(eye)+.08
    for kind in ["infantry","vehicle"]:
        var u = f.units.filter(func(x):return x.team==0 and x.kind==kind)[0]
        place(u,eye)
        f.hud.select_all(u)
        f.orders.command(KEY_V)
        f.orders.yaw = atan2(axis.x,axis.z)+.24
        f.orders.pitch = -.129 if kind=="infantry" else -.18
        f.orders.command(KEY_I)
        f.orders.camera_step(.64)
        await shot(tag+kind)
        f.orders.leave()
        place(u,Vector3(0,0,800))
    camera(p+axis*74.+Vector3.UP*61,p)
    await shot(tag+"rts")

func facade(kind: String, label: String, height := 1.68) -> void:
    var lot = f.obstacles.filter(func(o):return o.has("garrison") and o.node.get_meta("architecture","")==kind)[0]
    var p: Vector3 = lot.position
    var eye: Vector3 = p+lot.node.basis.z*(lot.radius+8.)+lot.node.basis.x*6.
    eye.y = f.terrain_height_at(eye)+height
    camera(eye,p+Vector3.UP*2.)
    await shot(label,10)

func regions() -> void:
    level("forest",64402,"local")
    var g = f.battlefield_generator
    # Look into the treeline from the nearest clear road shoulder.
    var best := INF
    var t := Vector3.ZERO
    var p := Vector3.ZERO
    for group in g.trunks.values():
        if group.size()<6:
            continue
        for tree in group:
            var v := Vector2(tree.x,tree.z)
            for r in g.district.bins.get(Vector2i((v/64.).floor()),[]):
                var at := Geometry2D.get_closest_point_to_segment(v,r.a,r.b)
                var error := absf(v.distance_to(at)-r.w*.5-7.)
                if error<best:
                    best = error
                    t = tree
                    var eye: Vector2 = at+at.direction_to(v)*r.w*.45
                    p = Vector3(eye.x,0,eye.y)
    p.y = f.terrain_height_at(p)+1.46
    camera(p,t+Vector3.UP*1.66)
    await shot("forest",15)
    if "woods" in OS.get_cmdline_user_args():
        return
    await facade("brick","village")
    level("urban",86277,"local")
    await facade("works","works",2.8)
    await facade("apartments","residential")
    level("temperate",442217,"local")
    await facade("farm","farm")
    level("snow",20301,"local")
    await facade("farm","winter")

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    DirAccess.make_dir_recursive_absolute("res://tools/reports")
    if "baseline" in OS.get_cmdline_user_args():
        var main = load("res://scenes/main.tscn").instantiate()
        root.add_child(main)
        game = main.get_node("GameManager")
        game.save_system = SaveSystem.new("user://phase6e_capture")
        game.set_process(false)
        game.start_new_game("usa")
        await process_frame
        await process_frame
        assert(game.order_formation(ID,Vector2(-121.49,38.58)))
        assert(game.negotiate("gbr","war"))
        GameState.Forces.settle(game.game_state.formations.formation_gbr_mobile,game.formation_location(ID),game.game_state.simulation_unix_time)
        assert(game.intercept(ID))
        print("Campaign intercept ",game.battle_host.key)
        main.free()
        await compare("before_")
    elif "shower" in OS.get_cmdline_user_args():
        level("urban",86277,"local")
        await facade("apartments","rain")
    elif "regions" in OS.get_cmdline_user_args():
        await regions()
    else:
        await compare("after_")
    f.free()
    quit()
