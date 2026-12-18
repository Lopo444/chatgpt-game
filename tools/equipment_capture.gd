extends SceneTree
# Inspect actual scene actors in a fixed, paused deployment.
func _initialize() -> void:
    run.call_deferred()

func snap(key: String, frames := 4) -> void:
    for i in frames:
        await RenderingServer.frame_post_draw
    var img := root.get_texture().get_image()
    var path := "res://tools/reports/".path_join("kit6_"+key)
    img.save_png(path+".png")
    img.resize(680,383,Image.INTERPOLATE_LANCZOS)
    img.save_png(path+"_small.png")
    print(key)

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    DirAccess.make_dir_recursive_absolute("res://tools/reports")
    var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    field.map_size = "sector"
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    for child in field.get_children():
        if child is CanvasLayer:
            child.hide()
    var cam: Camera3D = field.camera
    for team in 2:
        var label := "abrams" if team==0 else "leopard"
        var group = field.units.filter(func(a):return a.kind=="vehicle" and a.team==team)
        for u in group.slice(0,2):
            var v = u.presentation
            var axis: Basis = v.global_basis
            cam.position = u.position+axis*Vector3(6,3.6,-7)
            cam.look_at(u.position+Vector3.UP*1.42)
            await snap(label+"_"+u.kit.variant)
            if u.kit.variant=="guard":
                u.possessed = true
                u.aim_point = u.position+axis*Vector3(-25,6,-38)
                for step in 35:
                    v.advance(-axis.z*2.,.016)
                await snap(label+"_traverse")
                if u.begin_shot():
                    var origin = v.shot_origin(u.aim_point)
                    field.show_tracer(origin,u.aim_point,team,u.kit.spec.arms[0],u.shots_fired)
                    field.effects.advance(.019)
                    await snap(label+"_shot",1)
                    field.effects.advance(1.)
                    field._clean_tracers(1.)
                for i in 2:
                    u.take_hit(u.max_hp*.08,axis.x)
                    u.take_hit(u.max_hp*.08,-axis.z)
                v.advance(Vector3.ZERO,.1)
                await snap(label+"_damage")
    var unit = field.units.filter(func(a):return a.team==0 and a.kind=="infantry" and a.kit.variant=="observer")[0]
    var visual = unit.presentation
    var player = visual.player
    for pose in ["aim","low","flat","low_reload","reload","fire"]:
        var center = unit.position+Vector3.UP*(.37 if pose=="flat" else (1. if pose.begins_with("low") else 1.37))
        cam.position = center+Vector3(1.27,.22,-.84)
        cam.look_at(center)
        await process_frame
        player.active = true
        visual.motion.reload_active = pose.ends_with("reload")
        player.play("ops/"+pose,0)
        player.seek(player.current_animation_length*.42,true)
        player.pause()
        await snap(pose)
    unit.kit.cycle()
    unit.apply_weapon()
    player.active = true
    player.play("ops/aim",0)
    player.seek(.3,true)
    player.pause()
    await snap("brace")
    unit.kit.cycle()
    unit.apply_weapon()
    field.selected.clear()
    field.selected.append(unit)
    field.orders.toggle()
    field.orders.yaw = 0.
    field.orders.command(KEY_I)
    field.paused = false
    for slot in 2:
        field.orders.camera_step(.5)
        var label: String = unit.kit.spec.arms[slot]
        await snap(label)
        unit.begin_shot()
        field.orders.camera_step(.01)
        await snap(label+"_shot")
        unit.kit.reload_weapon()
        unit.kit.advance(unit.kit.remaining*.5)
        field.orders.camera_step(.1)
        await snap(label+"_reload")
        unit.kit.advance(5.)
        unit.cooldown_left = 0.
        unit.kit.cycle()
        unit.apply_weapon()
    field.orders.leave()
    field.free()
    quit()
