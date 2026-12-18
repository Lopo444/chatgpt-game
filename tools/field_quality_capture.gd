extends SceneTree
var f
var cam: Camera3D

func _initialize() -> void:
    run.call_deferred()

func frame(key: String, point: Vector3, offset: Vector3) -> void:
    cam.position = point+offset
    cam.look_at(point)
    for i in 4:
        await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var path := "res://tools/reports/".path_join("quality_"+key)
    print(key," ",image.get_size()," ",image.save_png(path+".png"))
    image.resize(640,360,Image.INTERPOLATE_LANCZOS)
    image.save_png(path+"_small.png")

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    DirAccess.make_dir_recursive_absolute("res://tools/reports/")
    f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    f.map_size = "medium"
    root.add_child(f)
    f.set_physics_process(false)
    f.set_process(false)
    for child in f.get_children():
        if child is CanvasLayer:
            child.hide()
    cam = f.camera
    f.paused = false
    var base: Vector3 = f.blue_spawn
    var tank = f.units[32]
    for u in f.units:
        u.presentation.advance(Vector3.ZERO,.2)
    await frame("platoon",base+Vector3.FORWARD*11,Vector3(3,15,17))
    await frame("armor",base+Vector3.BACK*4,Vector3(22,20,29))
    var before: int = f.units.size()
    f.objectives.command_points[0] = f.catalog.wave.cost
    f._reinforce()
    assert(f.units.size()>before)
    for i in range(before,f.units.size()):
        f.units[i].select(true)
        print("Arrival ",f.units[i].position)
    await frame("reinforcements",base+Vector3.FORWARD*9,Vector3(0,36,24))
    for i in range(before,f.units.size()):
        f.units[i].select(false)
    var center := Vector3.ZERO
    for i in [2,4,6,8]:
        var u = f.units[i]
        center += u.position*.25
        u.take_hit(u.hp,Vector3.RIGHT if i==4 else Vector3.FORWARD)
    f.effects.advance(5.)
    f.remains.advance(5.)
    await frame("fallen",center,Vector3(2,6,9.2))
    f.remains.advance(295.)
    f.effects.advance(295.)
    print("age ",f.remains.clock," visible ",f.remains.bodies.size())
    await frame("five_minutes",center,Vector3(2,6,9.2))
    var target: Vector3 = tank.position+Vector3(-4,0,-25)
    target.y = f.terrain_height_at(target)
    tank.kit.vehicle.aim(tank.kit,tank.position,target,4.)
    tank.fire_at_point(target,f,f.obstacles)
    var event = f.tracers.back()
    print("Ground ",event.surface," ",event.end)
    f._clean_tracers(.25)
    f.effects.advance(.057)
    await frame("pavement",event.end+Vector3.UP*.65,Vector3(4,2.2,5))
    f.effects.advance(.32)
    await frame("road_dust",event.end+Vector3.UP*.65,Vector3(4,2.2,5))
    f.effects.advance(5.)
    target = tank.position+Vector3(3,0,-25)
    target.y = f.terrain_height_at(target)
    tank.cooldown_left = 0.
    tank.kit.advance(10.)
    tank.kit.vehicle.aim(tank.kit,tank.position,target,4.)
    tank.fire_at_point(target,f,f.obstacles)
    event = f.tracers.back()
    print("Ground ",event.surface," ",event.end)
    assert(event.surface=="soil")
    f._clean_tracers(.25)
    f.effects.advance(.057)
    await frame("earth",event.end+Vector3.UP*.65,Vector3(4,2.2,5))
    f.effects.advance(.32)
    await frame("dust",event.end+Vector3.UP*.65,Vector3(4,2.2,5))
    f.effects.advance(5.)
    target = tank.position+Vector3(-4,0,-25)
    target.y = f.terrain_height_at(target)
    var enemy = f.units[33]
    enemy.position = target
    enemy.presentation.advance(Vector3.ZERO,.3)
    tank.cooldown_left = 0.
    tank.kit.advance(10.)
    tank.kit.vehicle.aim(tank.kit,tank.position,enemy.position+Vector3.UP*1.5,4.)
    for seed_value in range(1,100):
        tank.rng.seed = seed_value
        if tank.rng.randf()<.035:
            tank.rng.seed = seed_value
            break
    tank._fire(enemy,f)
    event = f.tracers.back()
    print("Vehicle ",event.surface," ",event.end," hp ",enemy.hp)
    f._clean_tracers(.25)
    f.effects.advance(.067)
    await frame("strike",event.end,Vector3(6,2.2,6))
    f.effects.advance(.12)
    await frame("smoke",event.end,Vector3(6,2.2,6))
    f.free()
    quit()
