extends "res://tools/arms_capture.gd"
## Use --fixed-fps 30 --write-movie outside the project. Four 120 Hz
## substeps per output frame keep the input and visual clocks together.
func run() -> void:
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
            hud = child
    place(f.units[0])
    for i in 510:
        match i:
            37: u.kit.fire.aiming = true
            76: u.kit.fire.aiming = false
            86,118,153:
                o.command(KEY_M)
            170:
                o.command(KEY_M)
                o.command(KEY_R)
            200:
                o.leave()
                angle(Vector3(3.4,1.85,3.5),1.08)
            232: place(u)
            268: o.command(KEY_Y)
            314: u.kit.fire.aiming = true
            337: u.kit.fire.aiming = false
            351:
                o.leave()
                u.kit.configure_package("observer")
                u.apply_weapon()
                place(u)
                o.command(KEY_Y)
            393: u.kit.fire.aiming = true
            420: u.kit.fire.aiming = false
            442:
                o.leave()
                hud.hide()
                u.select(false)
                u.presentation.flag.hide()
                angle(Vector3(-1.76,1.56,-.82),1.23)
                u.presentation.rotation.y = 0.
        if o.actor:
            var down := smoothstep(72.,149.,i)*(1.-smoothstep(150.,181.,i))
            down += smoothstep(280.,303.,i)*(1.-smoothstep(310.,327.,i))
            o.pitch = -.068-.20*down
            o.yaw = -.16+.093*sin(i*.031)
            var press := i in [53,69,96,294,305,329,412] or i>=124 and i<148 or i>=154 and i<161
            advance(press,4)
        else:
            f.effects.advance(1./30.)
            f._clean_tracers(1./30.)
            u.kit.advance(1./30.)
            u.cooldown_left = maxf(0.,u.cooldown_left-1./30.)
            if i in [457,471]:
                u.fire_at_point(u.position+Vector3(0,1.27,-20),f,[])
            var velocity := Vector3.FORWARD*4.25 if i>=482 else Vector3.ZERO
            if i>=482:
                u.position += velocity/30.
                angle(Vector3(-2.18,1.35,-1.08),1.05)
            u.presentation.advance(velocity,1./30.)
        f.hud.refresh(1./30.)
        if i in [53,69,105,150,174,212,232,266,310,412,471]:
            print("Frame ",i,"  ",u.kit.fire.mode(u.kit),"  ",u.kit.rounds(),"  timer ",u.kit.remaining,"  shots ",u.shots_fired)
        await RenderingServer.frame_post_draw
    finish()
