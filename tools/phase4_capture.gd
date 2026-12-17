extends SceneTree
func _initialize():
    run.call_deferred()

func snap(key):
    await RenderingServer.frame_post_draw
    var img = root.get_texture().get_image()
    DirAccess.make_dir_recursive_absolute("res://tools/reports")
    var path = "res://tools/reports/".path_join("p4_")+key+str(root.size.x)
    img.save_png(path+".png")
    img.resize(480,270,Image.INTERPOLATE_LANCZOS)
    img.save_png(path+"_s.png")
    print(key,root.size)

func run():
    var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    root.add_child(field)
    await process_frame
    await RenderingServer.frame_post_draw
    field.set_process(false)
    field.set_physics_process(false)
    for child in field.get_children():
        if child is CanvasLayer:
            child.hide()
    var u = field.units.filter(func(x):return x.team==0 and x.kind=="infantry")[0]
    var view = u.presentation
    var cam = field.camera
    var p = u.position
    for width in ([] if "extra" in OS.get_cmdline_user_args() else [1920,2560]):
        await process_frame
        root.size = Vector2i(width,width*9/16)
        for pose in ["aim","march","run","low","sneak","down","flat","crawl","flat_fire","reload","hit","die"]:
            var focus = p+Vector3.UP*(0.36 if pose in ["flat","crawl","flat_fire"] else 0.88)
            cam.position = focus + Vector3(1.9,0.42,-1.15)
            cam.look_at(focus)
            print(pose)
            await process_frame
            var player = view.player
            player.active = true
            player.play("ops/"+pose,0)
            player.seek(player.current_animation_length*0.45,true)
            player.pause()
            await snap(pose)
    var tank = field.units.filter(func(x):return x.team==0 and x.kind=="vehicle")[0]
    var depot = field.obstacles.filter(func(x):return x.has("garrison") and x.node.has_node("field_depot"))[0]
    var index = field.obstacles.find(depot)
    view.player.play("ops/ready",0)
    view.player.advance(.15)
    field.selected.clear()
    field.selected.append(u)
    field.orders.toggle()
    field.orders.yaw = atan2(u.position.x-tank.position.x,u.position.z-tank.position.z)
    field.orders.command(KEY_I)
    field.paused = false
    field.orders.camera_step(.4)
    await both("first")
    u.begin_shot()
    u.kit.reload_weapon()
    u.kit.advance(u.kit.remaining*.5)
    field.orders.camera_step(.1)
    await both("first_reload")
    field.orders.leave()
    var t = tank.presentation
    cam.position = tank.position+Vector3(7,3.6,7)
    cam.look_at(tank.position+Vector3.UP)
    t.advance(Vector3.FORWARD*5,.1)
    await both("armor")
    t.advance(Vector3.FORWARD*5,.05)
    t.shot_origin(tank.position+Vector3(-10,6,-16))
    await both("turret")
    cam.position = depot.position+Vector3(9,7,11)
    cam.look_at(depot.position+Vector3.UP*2.5)
    await both("whole")
    for amount in [40,35,25]:
        field.damage_structure(index,amount)
        field.effects.advance(.45)
        await both("hp"+str(depot.garrison.integrity))
    field.effects.advance(30)
    await both("ruin")
    quit()

func both(label):
    for width in [1920,2560]:
        await process_frame
        root.size = Vector2i(width,width*9/16)
        await process_frame
        await snap(label)
