extends SceneTree
var f
var u
var cam: Camera3D
var hud: CanvasLayer
var o
var prefix := "before_" if OS.get_environment("FIELD_SIMPLE_VIEW")=="1" else "after_"

func _initialize() -> void:
    run.call_deferred()

func frame(key: String, count := 4) -> void:
    f.hud.refresh(.3)
    if u.presentation.motion:
        print("POSE ",u.presentation.player.current_animation," ",u.presentation.player.active," ",u.presentation.motion.close_arm!=null)
    print("STATE ",key," #",u.tactical_id," ",u.kit.variant," ",u.kit.fire.mode(u.kit)," ",u.kit.rounds()," shots ",u.shots_fired," reload ",u.kit.remaining)
    for i in count:
        await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    var path := "res://tools/reports/".path_join("arms_"+prefix+key)
    print(key," ",image.get_size()," ",image.save_png(path+".png"))
    image.resize(800,450,Image.INTERPOLATE_LANCZOS)
    image.save_png(path+"_small.png")

func place(soldier) -> void:
    u = soldier
    u.position = Vector3(-20,0,64)
    u.position.y = f.terrain_height_at(u.position)+.08
    u.move_goal = u.position
    f.hud.select_all(u)
    o.command(KEY_V)
    o.pitch = -.068
    o.yaw = -.16
    o.command(KEY_I)
    o.camera_step(.6)

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    DirAccess.make_dir_recursive_absolute("res://tools/reports/")
    f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    f.map_size = "medium"
    root.add_child(f)
    f.set_physics_process(false)
    f.set_process(false)
    f.paused = false
    cam = f.camera
    o = f.orders
    for child in f.get_children():
        if child is CanvasLayer:
            child.hide()
            hud = child
    if RenderingServer.get_current_rendering_method()=="forward_plus":
        root.msaa_3d = Viewport.MSAA_2X
        prefix = "quality_"
    place(f.units[0])
    await frame("rifle")
    if prefix=="before_":
        o.command(KEY_Y)
        o.camera_step(.6)
        await frame("pistol")
        finish()
        return
    hud.show()
    u.kit.fire.aiming = true
    o.camera_step(.4)
    await frame("ads")
    u.kit.fire.aiming = false
    o.camera_step(.4)
    advance(true,3)
    await frame("semi")
    advance(false,48)
    o.command(KEY_M)
    advance(true,1)
    advance(false,23)
    await frame("burst")
    advance(false,54)
    o.command(KEY_M)
    advance(true,41)
    await frame("auto")
    advance(false,56)
    o.command(KEY_M)
    advance(true,8)
    await frame("safe")
    advance(false,6)
    o.command(KEY_M)
    o.command(KEY_R)
    advance(false,int(120*u.kit.rule().reload*.34))
    await frame("reload")
    o.command(KEY_V)
    print("RTS ",u.kit.snapshot())
    angle(Vector3(4.7,3.6,5.2),.95)
    for i in 6:
        await RenderingServer.frame_post_draw
    pose(Vector3.ZERO,.014)
    await frame("rts")
    place(u)
    await frame("resume")
    print("RESUME ",u.kit.snapshot())
    advance(false,320)
    o.command(KEY_Y)
    o.camera_step(.138)
    await frame("swap")
    o.camera_step(.4)
    hud.hide()
    await frame("pistol")
    hud.show()
    u.kit.fire.aiming = true
    o.camera_step(.4)
    await frame("pistol_ads")
    u.kit.fire.aiming = false
    o.camera_step(.4)
    advance(true,4)
    await frame("slide")
    advance(false,76)
    o.command(KEY_Y)
    o.leave()
    u.kit.configure_package("observer")
    u.apply_weapon()
    place(u)
    await frame("optic")
    u.kit.fire.aiming = true
    o.camera_step(.4)
    await frame("scope")
    u.kit.fire.aiming = false
    o.pitch = -.31
    o.camera_step(.5)
    advance(true,1)
    advance(false,18)
    await frame("dust")
    advance(false,135)
    o.leave()
    hud.hide()
    await inspect_world()
    # Let the last local voice drain before tearing down the AudioServer.
    await create_timer(.84).timeout
    finish()

func finish() -> void:
    o.leave()
    f.free()
    quit()

# Run the ordinary commands and simulation in small deterministic time slices.
func advance(held: bool, count: int) -> void:
    var dt := 1./120.
    for i in count:
        o.drive(Vector2.ZERO,root.get_visible_rect().size*.5,held)
        f.effects.advance(dt)
        u.tick(dt,[],f.navigation.grids.infantry,f.obstacles,f.battlefield_half,f)
        f._clean_tracers(dt)
        o.camera_step(dt)
        u.presentation.advance(Vector3.ZERO,dt)

func angle(offset: Vector3, height: float) -> void:
    cam.global_position = u.position+offset
    cam.look_at(u.position+Vector3.UP*height)

func pose(velocity: Vector3, dt: float) -> void:
    u.presentation.advance(velocity,dt)
    if u.presentation.player:
        u.presentation.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
        u.presentation.player.advance(dt)

func inspect_world() -> void:
    var v = u.presentation
    if not v.motion:
        return
    u.select(false)
    v.flag.hide()
    angle(Vector3(-1.72,1.54,-.76),1.25)
    for i in 5:
        await RenderingServer.frame_post_draw
    u.target = f.units.back()
    v.rotation.y = 0.
    pose(Vector3.ZERO,.24)
    pose(Vector3.ZERO,.25)
    u.target = null
    u.fire_at_point(u.position+Vector3(0,1.2,-25),f,[])
    pose(Vector3.ZERO,.027)
    await frame("third")
    print("RTS DISCHARGE ",u.kit.rounds()," ",u.kit.fire.mode(u.kit))
    f._clean_tracers(.6)
    f.effects.advance(2.)
    angle(Vector3(-2.35,1.1,-1.65),.91)
    u.cooldown_left = 0.
    u.kit.advance(.5)
    for i in 22:
        pose(Vector3.FORWARD*4.4,.024)
    await frame("move")
    u.set_posture(1)
    angle(Vector3(-1.7,1.04,1.1),.95)
    for i in 16:
        pose(Vector3.ZERO,.025)
    await frame("crouch")
    u.set_posture(2)
    angle(Vector3(1.64,.64,-1.6),.34)
    for i in 54:
        pose(Vector3.ZERO,.025)
    await frame("prone")
    u.set_posture(0)
    pose(Vector3.ZERO,1.)
    pose(Vector3.ZERO,1.)
    var tank = f.units.filter(func(x):return x.team==1 and x.kind=="vehicle")[0]
    tank.position = u.position+Vector3.FORWARD*9.
    tank.position.y = f.terrain_height_at(tank.position)
    tank.presentation.rotation.y = PI*.5
    u.base_accuracy = 12.
    u.rng.seed = 63
    u._fire(tank,f)
    var hit = f.tracers.back()
    print("CONTACT ",hit.surface," ",hit.end," HP ",tank.hp)
    cam.global_position = hit.end+Vector3(1.35,.48,2.3)
    cam.look_at(hit.end)
    f._clean_tracers(.35)
    f.effects.advance(.075)
    await frame("armor")
    print("RESOLVED HP ",tank.hp)
    f.effects.advance(2.)
    # Exercise an actual generated wall rather than placing an effects prop.
    var block = f.obstacles.filter(func(x):return x.kind=="building" and x.has("garrison"))[0]
    u.position = block.position+Vector3.BACK*(block.radius+5.)
    u.position.y = f.terrain_height_at(u.position)
    u.cooldown_left = 0.
    u.kit.advance(.4)
    u.fire_at_point(block.position+Vector3.UP*1.45,f,f.obstacles)
    if not f.tracers.is_empty():
        var contact = f.tracers.back()
        print("WALL ",contact.surface," ",contact.end)
        cam.global_position = contact.end+Vector3(1.,.44,3.4)
        cam.look_at(contact.end)
        f._clean_tracers(.31)
        f.effects.advance(.13)
        await frame("wall")
