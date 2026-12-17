extends SceneTree

func _initialize() -> void:
    capture.call_deferred()

func save_frame(label: String) -> void:
    await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    print(label, frame.get_size(), " draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
    frame.save_png("res://tools/reports/"+label+".png")
    frame.resize(720,405,Image.INTERPOLATE_LANCZOS)
    frame.save_png("res://tools/reports/"+label+"_small.png")

func capture() -> void:
    DirAccess.make_dir_recursive_absolute("res://tools/reports")
    var battle = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    root.add_child(battle)
    var tank
    for u in battle.units:
        if u.kind == "vehicle" and u.team == 0:
            tank = u
            break
    tank.select(true)
    battle.camera_position = tank.global_position + Vector3(0,22,19)
    battle.camera_pitch = -0.85
    battle.middle_drag = true
    battle._update_camera()
    battle.paused = false
    for width in [1920,2560]:
        root.size = Vector2i(width,width*9/16)
        for i in 12:
            await process_frame
        var start := Time.get_ticks_usec()
        for i in 45:
            await RenderingServer.frame_post_draw
        print("mean frame ms ", (Time.get_ticks_usec()-start)/45000.0)
        await save_frame("field_"+str(width))
    battle.paused = true
    battle.set_process(false)
    battle.set_physics_process(false)
    battle.camera.position = tank.global_position + Vector3(6,5,7)
    battle.camera.look_at(tank.global_position+Vector3.UP)
    await save_frame("armor")
    for child in battle.get_children():
        if child is CanvasLayer:
            child.hide()
    for id in ["f22a","utility_helicopter","tracked_ifv","rifle_squad","temperate_small_building"]:
        var obj = battle.catalog.registry.resolve_scene(id).instantiate()
        battle.add_child(obj)
        obj.position = Vector3(0,65,0)
        var dist := float({"f22a":19,"rifle_squad":2.1,"temperate_small_building":13}.get(id,11))
        var focus: Vector3 = obj.position + Vector3.UP * (0.94 if id == "rifle_squad" else 1.5)
        battle.camera.position = focus + Vector3(0.85,0.46,-0.69)*dist
        battle.camera.look_at(focus)
        await save_frame(id)
        obj.free()
    quit()
