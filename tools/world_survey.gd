extends SceneTree
## Pan the real game camera through the generated sectors. Warm up separately.
var renderer := RenderingServer.get_current_rendering_method()
func _initialize() -> void:
    run.call_deferred()

func capture(key: String) -> void:
    await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var path := "res://tools/reports/".path_join("survey_"+renderer+"_"+key+str(root.size.x))
    image.save_png(path+".png")
    image.resize(600,338,Image.INTERPOLATE_LANCZOS)
    image.save_png(path+"_s.png")

func run() -> void:
    DirAccess.make_dir_recursive_absolute("res://tools/reports")
    var args = OS.get_cmdline_user_args()
    var sizes := ["bavaria","ukraine","sector","local","region","theater"]
    if args.size():
        sizes.assign(args)
    Engine.max_fps = 0
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    for key in sizes:
        var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
        field.map_size = key
        var before := Time.get_ticks_usec()
        root.add_child(field)
        var setup := Time.get_ticks_usec()-before
        field.set_physics_process(false)
        field.set_process(false)
        var gen = field.battlefield_generator
        var plan = gen.district
        var cam: Camera3D = field.camera
        var center := Vector3.ZERO
        if plan.accepted.size():
            var nearest := INF
            for row in plan.accepted:
                if row[0].length()<nearest:
                    nearest = row[0].length()
                    center = Vector3(row[0].x,0,row[0].y)
        center.y = field.terrain_height_at(center)
        before = Time.get_ticks_usec()
        var route = field.navigation.route(field.blue_spawn,field.red_spawn,"vehicle")
        print("MAP ",key," ",renderer," setup_ms ",setup/1000.," gen_ms ",gen.report.elapsed_ms," route_ms ",(Time.get_ticks_usec()-before)/1000.," path ",route.size()," sites ",plan.accepted.size()," counts ",gen.report.counts," center ",center)
        for child in field.get_children():
            if child is CanvasLayer:
                child.hide()
        for width in [1920,2560]:
            root.size = Vector2i(width,width*9/16)
            cam.position = center+Vector3(60,195,120)
            cam.look_at(center)
            for i in 15:
                await RenderingServer.frame_post_draw
            var times := []
            var start := Time.get_ticks_usec()
            var change := 0
            for i in 100:
                var t := i/99.0
                var turn := Time.get_ticks_usec()
                cam.position = center+Vector3(80,lerpf(180,32,t),100).rotated(Vector3.UP,t*1.6)
                cam.look_at(center)
                change += Time.get_ticks_usec()-turn
                await RenderingServer.frame_post_draw
                var now := Time.get_ticks_usec()
                times.append(now-start)
                start = now
            times.sort()
            print("VIEW ",key," ",width," fps ",snappedf(100000000.0/times.reduce(func(a,b):return a+b),.1),
                " p95_ms ",times[94]/1000.," camera_us ",change/100.," static_MiB ",int(OS.get_static_memory_usage()/1048576.)," video_MiB ",int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.)," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
            if key in ["bavaria","ukraine","sector"]:
                for shot in ["high","town","trees","troops","street"]:
                    var aim := center
                    var offset := Vector3(54,85,58)
                    if shot=="high":
                        offset = Vector3(50,510,260)
                    if shot=="trees":
                        var tree = field.find_child("ForestCanopies",true,false)
                        if tree:
                            aim = tree.multimesh.get_instance_transform(0).origin
                        offset = Vector3(17,14,21)
                    if shot=="troops":
                        aim = field.blue_spawn+Vector3.FORWARD*13
                        offset = Vector3(24,24,35)
                    if shot=="street":
                        var best := INF
                        for road in plan.roads:
                            var pt: Vector2 = (road.a+road.b)*.5
                            if road.w>=5 and pt.length()<best:
                                best = pt.length()
                                aim = Vector3(pt.x,0,pt.y)
                                aim.y = field.terrain_height_at(aim)+1.65
                                var axis: Vector2 = road.a.direction_to(road.b)
                                offset = Vector3(axis.x,0.38,axis.y)*5
                    cam.position = aim+offset
                    cam.look_at(aim)
                    if shot=="troops":
                        field.show_tracer(aim,aim+Vector3(30,2,-40),0,"tank_gun_120mm",1)
                        field._clean_tracers(.04)
                        field.effects.burst(aim+Vector3(28,1,-38),true)
                        field.effects.advance(.16)
                    for j in 4:
                        await process_frame
                    await capture(key+"_"+shot)
                    field._clean_tracers(1)
                    field.effects.advance(30)
        if key in ["bavaria","ukraine","sector"]:
            var u = field.units.filter(func(x):return x.team==0 and x.kind=="infantry")[0]
            field.selected.clear()
            field.selected.append(u)
            field.orders.toggle()
            field.orders.yaw = atan2(u.position.x-center.x,u.position.z-center.z)
            field.orders.command(KEY_I)
            field.paused = false
            field.orders.camera_step(.4)
            for width in [1920,2560]:
                root.size = Vector2i(width,width*9/16)
                for frame in 5:
                    await process_frame
                await capture(key+"_first")
            field.orders.leave()
        field.free()
        await process_frame
    quit()
