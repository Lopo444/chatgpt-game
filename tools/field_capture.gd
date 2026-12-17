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
    tank.take_hit(1,Vector3(6,0,7))
    battle.effects.advance(0.09)
    await save_frame("impact")
    battle.effects.advance(30)
    battle.camera.position = tank.global_position + Vector3(7,3.8,-9)
    battle.camera.look_at(tank.global_position+Vector3.UP*1.45)
    await save_frame("combined")
    for child in battle.get_children():
        if child is CanvasLayer:
            child.hide()
    var soldier = battle.units.filter(func(u): return u.team == 0 and u.kind == "infantry")[0]
    var focus_point: Vector3 = soldier.global_position + Vector3.UP
    battle.camera.position = focus_point + Vector3(1.45,0.32,-1.42)
    battle.camera.look_at(focus_point)
    await save_frame("soldier")
    if soldier.presentation.player:
        for action in ["walk","sprint","fall"]:
            var anim: AnimationPlayer = soldier.presentation.player
            anim.play(action,0.0)
            anim.seek(2.6 if action == "fall" else 0.35,true)
            if action == "fall":
                battle.camera.position = focus_point + Vector3(2.35,1.3,-1.42)
                battle.camera.look_at(focus_point - Vector3.UP*0.75)
            await save_frame(action)
    for entry in battle.obstacles:
        if entry.has("garrison") and entry.node.has_node("field_depot"):
            battle.camera.position = entry.position + Vector3(9,8,10)
            battle.camera.look_at(entry.position+Vector3.UP*2)
            await save_frame("warehouse")
            battle.damage_structure(battle.obstacles.find(entry),100)
            await save_frame("ruins")
            break
    var opponent = battle.units.filter(func(u):return u.kind=="vehicle" and u.team==1)[0]
    battle.camera.position = opponent.position + Vector3(6,4,8)
    battle.camera.look_at(opponent.position+Vector3.UP)
    await save_frame("leopard")
    # Place catalog-only vehicles on a cleared patch for scale review.
    var pad: Vector3 = tank.position + Vector3.UP * 0.075
    for u in battle.units:
        u.hide()
    for id in ["f22a","utility_helicopter","tracked_ifv","rifle_squad","temperate_small_building"]:
        var obj = battle.catalog.registry.resolve_scene(id).instantiate()
        battle.add_child(obj)
        var animator = obj.find_child("AnimationPlayer",true,false)
        if animator and animator.has_animation("idle"):
            animator.play("idle")
            animator.advance(0)
        obj.position = Vector3(0,65,0) if id in ["f22a","utility_helicopter"] else pad
        var dist := float({"f22a":19,"rifle_squad":2.1,"temperate_small_building":13}.get(id,11))
        var focus: Vector3 = obj.position + Vector3.UP * (0.94 if id == "rifle_squad" else 1.5)
        battle.camera.position = focus + Vector3(0.85,0.46,-0.69)*dist
        battle.camera.look_at(focus)
        await save_frame(id)
        obj.free()
    for group in battle.catalog.registry.manifest.support_visuals.values():
        for key in group:
            var packed = battle.catalog.registry.local_scene(key)
            if not packed:
                continue
            var display = packed.instantiate()
            battle.add_child(display)
            display.position = Vector3(0,65,0) if key=="f35a" else pad
            var span := float({"f35a":18,"s400_radar":16,"s350":15,"iskander":14,"ozelot":6,"scout":7}.get(key,10))
            var center: Vector3 = display.get_node("CameraFocus").global_position
            battle.camera.position = center+Vector3(0.86,0.43,-0.69)*span
            battle.camera.look_at(center)
            await save_frame(key)
            display.free()
    quit()
