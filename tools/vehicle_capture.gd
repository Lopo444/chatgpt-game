extends SceneTree
var field
var camera: Camera3D
var hud: CanvasLayer

func _initialize() -> void:
    run.call_deferred()

func frame(key: String, steps := 3) -> void:
    for i in steps:
        await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var path := "res://tools/reports/".path_join("mechanics_"+key)
    print(key," ",image.get_size()," result ",image.save_png(path+".png"))
    image.resize(640,360,Image.INTERPOLATE_LANCZOS)
    image.save_png(path+"_small.png")

func focus(unit, offset: Vector3, height := 1.5) -> void:
    camera.position = unit.position+offset
    camera.look_at(unit.position+Vector3.UP*height)

func step(u, frames: int) -> void:
    for i in frames:
        u.tick(1./60,[],field.navigation.grids.vehicle,field.obstacles,field.battlefield_half,field)
        u.presentation.advance(u.velocity,1./60)

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    DirAccess.make_dir_recursive_absolute("res://tools/reports/")
    field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    field.map_size = "sector"
    root.add_child(field)
    field.set_physics_process(false)
    field.set_process(false)
    field.paused = false
    camera = field.camera
    for child in field.get_children():
        if child is CanvasLayer:
            child.hide()
            hud = child
    var tank = field.units.filter(func(a):return a.team==0 and a.kind=="vehicle")[0]
    var foe = field.units.filter(func(a):return a.team==1 and a.kind=="vehicle")[0]
    var rider = field.units[0]
    var best := 0.
    for x in range(-370,371,27):
        for z in range(-370,371,27):
            var p := Vector3(x,0,z)
            p.y = field.terrain_height_at(p)+.08
            var grade: float = absf(p.y-field.terrain_height_at(p+Vector3.RIGHT*4))
            if grade<=best or field.terrain_movement_multiplier(p,"vehicle")<=0:
                continue
            if field.obstacles.any(func(a):return a.position.distance_to(p)<25+a.radius):
                continue
            tank.position = p
            best = grade
    var v = tank.presentation
    tank.move_goal = tank.position
    focus(tank,Vector3(7,3.2,-7))
    step(tank,50)
    await frame("stationary")
    tank.move_goal = tank.position+Vector3.FORWARD*36
    step(tank,110)
    focus(tank,Vector3(8,.98,-2),1.02)
    print("Travel ",tank.kit.vehicle.travel," slope ",v.gear.slope)
    await frame("moving")
    tank.move_goal = tank.position+Vector3.RIGHT*24
    step(tank,44)
    focus(tank,Vector3(-4,4.5,-8))
    print("Turn ",tank.kit.vehicle.travel," heading ",tank.kit.facing)
    await frame("turn")
    tank.move_goal = tank.position
    tank.possessed = true
    tank.aim_point = tank.position+Vector3(12,5,-31)
    step(tank,50)
    focus(tank,Vector3(8,3.2,-6))
    await frame("tracking")
    tank.trigger = true
    step(tank,1)
    print("Shot count ",tank.shots_fired," ammo ",tank.kit.rounds())
    field.effects.advance(.01)
    await frame("firing",1)
    field.effects.advance(8.)
    field._clean_tracers(2.)
    tank.trigger = false
    tank.possessed = false
    tank.aim_point = Vector3.INF
    rider.position = tank.position+v.global_basis.x*3.55
    rider.position.y = field.terrain_height_at(rider.position)+.08
    rider.move_goal = rider.position
    field.hud.select_all(tank)
    field.orders.command(KEY_L)
    step(tank,54)
    focus(tank,v.global_basis*Vector3(7,5.,2.))
    await frame("approach")
    var hatch = v.gear.hatch
    if hatch:
        camera.position = hatch.global_position+Vector3(1.45,2.,1.65)
        camera.look_at(hatch.global_position)
        await frame("abrams_lid")
        focus(tank,v.global_basis*Vector3(7,5.,2.))
    field.orders.command(KEY_N)
    await frame("boarding",2)
    await create_timer(.55).timeout
    field.hud.refresh(1.)
    if hud:
        hud.show()
    await frame("boarded")
    if hud:
        hud.hide()
    field.orders.command(KEY_V)
    field.orders.command(KEY_I)
    field.orders.pitch = -.29
    field.orders.camera_step(.1)
    await frame("crew_view")
    field.orders.leave()
    field.orders.command(KEY_O)
    focus(tank,(rider.position-tank.position).normalized()*10.+Vector3.UP*4.)
    await frame("exit",12)
    for i in 2:
        tank.take_hit(tank.max_hp*.08,v.global_basis.x)
    for i in 74:
        step(tank,1)
        field.effects.advance(1./60)
    focus(tank,v.global_basis*Vector3(6.,3.3,6.))
    await frame("damaged")
    var top = foe.presentation
    var center: Vector3 = top.turret.global_position
    camera.position = center+Vector3(1.75,3.25,1.55)
    camera.look_at(center+Vector3.UP*.96)
    top.gear.advance(top,Vector3.ZERO,.2)
    await frame("lid_closed")
    foe.kit.vehicle.cover_open = true
    top.gear.advance(top,Vector3.ZERO,.8)
    await frame("lid_open")
    field._spawn_unit(0,"vehicle",tank.position+Vector3.LEFT*22,"dragoon")
    var truck = field.units.back()
    truck.move_goal = truck.position+Vector3(9.,0.,-22.)
    focus(truck,Vector3(7,1.9,-3))
    step(truck,40)
    truck.move_goal = truck.position+Vector3(20.,0.,-5.)
    step(truck,3)
    focus(truck,Vector3(7,1.8,-4))
    await frame("dragoon")
    field.free()
    quit()
