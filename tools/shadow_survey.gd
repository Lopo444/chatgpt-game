extends SceneTree

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    root.size = Vector2i(1920,1080)
    DirAccess.make_dir_recursive_absolute("res://tools/reports")
    var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    field.map_size = "bavaria"
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    for child in field.get_children():
        if child is CanvasLayer:
            child.hide()
    var sun = field.find_children("*","DirectionalLight3D",true,false)[0]
    var defaults := DirectionalLight3D.new()
    var crowns := []
    var leaves := []
    var largest := 0
    var point := Vector3.ZERO
    for m in field.find_children("*","MultiMeshInstance3D",true,false):
        if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
            crowns.append(m)
            if m.multimesh.instance_count > largest:
                largest = m.multimesh.instance_count
                point = m.to_global(m.multimesh.get_instance_transform(0).origin)
        elif m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
            leaves.append(m)
    print("batches ",crowns.size()," cutouts ",leaves.size()," sample ",point)
    point.y = field.terrain_height_at(point)
    var cam: Camera3D = field.camera
    for mode in ["proxy","alpha"]:
        if mode=="alpha":
            for prop in ["directional_shadow_mode","directional_shadow_max_distance","directional_shadow_blend_splits","shadow_bias","shadow_normal_bias"]:
                sun.set(prop,defaults.get(prop))
            for m in crowns:
                m.hide()
            for m in leaves:
                m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        cam.position = point+Vector3(13,17,21)
        cam.look_at(point)
        var origin := cam.position
        var previous: Image
        for i in 3:
            cam.position = origin+Vector3.RIGHT*(.015 if i==2 else 0.)
            for j in 8:
                await process_frame
            await RenderingServer.frame_post_draw
            var frame := root.get_texture().get_image()
            if i==0:
                frame.save_png("res://tools/reports/shadow_"+mode+".png")
            else:
                var count := 0
                for x in range(320,1600,4):
                    for y in range(180,900,4):
                        if absf(frame.get_pixel(x,y).get_luminance()-previous.get_pixel(x,y).get_luminance())>.08:
                            count+=1
                print(mode," sample ",i," changed ",count," of 57600")
            previous = frame
    defaults.free()
    field.free()
    quit()
