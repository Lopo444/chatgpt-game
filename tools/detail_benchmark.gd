extends SceneTree

func _initialize() -> void:
    run.call_deferred()

func measure(label: String, field: Node3D) -> void:
    for i in 30:
        await RenderingServer.frame_post_draw
    var samples: Array[float] = []
    var start := Time.get_ticks_usec()
    for i in 120:
        await RenderingServer.frame_post_draw
        var end := Time.get_ticks_usec()
        samples.append(float(end-start)/1000.0)
        start = end
    samples.sort()
    var materials := {}
    for mesh in field.find_children("*","MeshInstance3D",true,false):
        if mesh.mesh:
            for j in mesh.mesh.get_surface_count():
                var mat = mesh.get_active_material(j)
                if mat:
                    materials[mat.get_instance_id()] = true
    for batch in field.find_children("*","MultiMeshInstance3D",true,false):
        if batch.multimesh and batch.multimesh.mesh:
            var source: Mesh = batch.multimesh.mesh
            for j in source.get_surface_count():
                var mat := source.surface_get_material(j)
                if mat:
                    materials[mat.get_instance_id()] = true
    print(label," ",root.size," mean_ms ",snappedf(samples.reduce(func(a,b):return a+b,0.0)/samples.size(),.001),
        " p95_ms ",snappedf(samples[113],.001)," VRAM_MiB ",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0,
        " texture_MiB ",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0," static_MiB ",OS.get_static_memory_usage()/1048576.0," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," materials ",materials.size())

func run() -> void:
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    for climate in ["temperate","urban","forest"]:
        var before := Time.get_ticks_usec()
        var battle = load("res://scenes/tactical/rts_demo.tscn").instantiate()
        battle.map_size = "huge"
        battle.map_biome = climate
        var region: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(battle.strategic_region_metadata))
        region.climate = climate
        if climate == "urban":
            region.urbanization = 1.0
            region.settlement_density = 3.0
        if climate == "forest":
            region.forest_cover = 1.0
        var path: String = "user://asset_bench_" + climate + ".json"
        var config := FileAccess.open(path,FileAccess.WRITE)
        config.store_string(JSON.stringify(region))
        config.close()
        battle.strategic_region_metadata = path
        root.add_child(battle)
        var stand = battle.find_child("ForestCanopies",true,false)
        print("biome ",battle.battlefield_generator.biome," trees ",stand.multimesh.instance_count if stand else 0)
        print("setup ",climate," ms ",(Time.get_ticks_usec()-before)/1000.0," units ",battle.units.size()," buildings ",battle.obstacles.filter(func(o):return o.has("garrison")).size())
        battle.middle_drag = true
        var center: Vector3 = battle.blue_spawn
        if climate=="urban":
            var buildings = battle.obstacles.filter(func(o):return o.has("garrison"))
            if buildings.size()>0:
                center = buildings[0].position
        if climate=="forest":
            center = Vector3.ZERO
        battle.camera_position = center + Vector3(0,68,31)
        battle.camera_pitch = -1.12
        battle._update_camera()
        battle.paused = false
        for width in [1920,2560]:
            root.size = Vector2i(width,width*9/16)
            await measure(climate,battle)
        if climate=="temperate":
            battle.set_physics_process(false)
            var peak := 0
            var begin := Time.get_ticks_msec()
            for step in 7200:
                if step%15==0:
                    battle.effects.burst(center+Vector3.UP,true)
                battle._physics_process(1.0/60.0)
                peak = maxi(peak,battle.effects.live.size())
                if step%60==0:
                    await RenderingServer.frame_post_draw
            print("120s simulation elapsed_ms ",Time.get_ticks_msec()-begin," peak_fx ",peak," ended ",battle.ended)
            battle.set_physics_process(true)
            await measure("effects",battle)
            battle.paused = true
            await measure("idle_animation",battle)
            for anim in battle.find_children("*","AnimationPlayer",true,false):
                anim.active = false
            await measure("disabled_animation",battle)
        battle.free()
        await process_frame
    quit()
