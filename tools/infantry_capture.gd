extends "res://tools/land_capture.gd"
var u
var v
var p: Vector3
var front: Vector3
var side: Vector3

func sample(direction: Vector3, frames: int) -> void:
    for i in frames:
        u.position += direction/60.
        u.position.y = f.terrain_height_at(u.position)+.08
        u.velocity = direction
        v.player.active = true
        v.advance(direction,1./60)

func stage(speed: float, posture: int, frames: int) -> void:
    u.set_posture(posture)
    place(u,p-front*(speed*frames/60.))
    sample(front*speed,frames)

func snap(key: String, offset: Vector3, height: float) -> void:
    var c: Vector3 = u.position+Vector3.UP*height
    camera(c+offset,c)
    await shot("6g_"+key,4)

func run():
    level("temperate",442217,"local")
    var lot = f.obstacles.filter(func(o):return o.has("garrison"))[0]
    var center: Vector3 = lot.position
    front = lot.node.basis.z.normalized()
    side = lot.node.basis.x.normalized()
    p = center+front*11.
    p.y = f.terrain_height_at(p)
    u = f.units.filter(func(a):return a.kind=="infantry" and a.team==0)[0]
    v = u.presentation
    v.flag.hide()
    var eye := side*2.3+front*1.35
    camera(p+eye+Vector3.UP,p+Vector3.UP*.85)
    var detail := "hands" in OS.get_cmdline_user_args()
    if not detail:
        stage(1.8,0,59)
        await snap("walk",eye,.84)
        stage(4.25,0,45)
        await snap("run",eye,.84)
        stage(6.3,0,48)
        await snap("sprint",eye,.84)
        stage(1.65,1,51)
        await snap("crouch",eye*.85,.65)
        stage(.85,2,95)
        await snap("prone",eye*.82+Vector3.UP*.35,.23)
        f.damage.crater(f,p)
        place(u,p-front*3.8)
        u.set_posture(0)
        sample(front*1.75,82)
        await snap("crater",side*2.85+front*.86+Vector3.UP*1.32,.62)
        p += side*5.
    stage(0.,0,62)
    u.kit.fire.aiming = true
    u.aim_point = u.position+front*28.+Vector3.UP*1.58
    u.possessed = true
    var focus := side*1.09+front*.76+Vector3.UP*.02
    camera(u.position+focus+Vector3.UP*1.37,u.position+Vector3.UP*1.37)
    sample(Vector3.ZERO,36)
    await snap("rifle",focus,1.35)
    u.kit.cycle()
    u.apply_weapon()
    sample(Vector3.ZERO,34)
    await snap("pistol",focus,1.35)
    u.kit.cycle()
    u.apply_weapon()
    u.kit.fire.aiming = false
    u.possessed = false
    sample(Vector3.ZERO,25)
    if not detail:
        u.take_hit(2)
        sample(Vector3.ZERO,10)
        await snap("hit",eye,.85)
        for label in ["reload","pistol_reload"]:
            if label=="pistol_reload":
                u.kit.cycle()
                u.apply_weapon()
                sample(Vector3.ZERO,25)
            u.kit.rounds()[0] -= 2
            u.kit.reload_weapon()
            for i in roundi(u.kit.rule().reload*.45*60):
                u.kit.advance(1./60)
                sample(Vector3.ZERO,1)
            await snap(label,focus*1.24,1.13)
            u.kit.advance(4.)
        u.kit.cycle()
        u.apply_weapon()
    f.hud.select_all(u)
    f.orders.command(KEY_V)
    f.orders.yaw = atan2(front.x,front.z)
    f.orders.pitch = -.083
    f.orders.camera_step(.65)
    await shot("6g_fps")
    u.kit.fire.aiming = true
    f.orders.camera_step(.4)
    await shot("6g_sights")
    f.orders.command(KEY_Y)
    u.kit.fire.aiming = false
    f.orders.camera_step(.5)
    await shot("6g_sidearm")
    f.orders.leave()
    if not detail:
        var squad = f.units.filter(func(a):return a.kind=="infantry" and a.team==0)
        for i in mini(9,squad.size()):
            u = squad[i]
            v = u.presentation
            v.flag.show()
            place(u,p+side*(i%3-1)*2.8-front*floori(i/3.)*2.65)
            sample(front*1.8,21+i*3)
        camera(p+front*6.+side*4.+Vector3.UP*6.,p-front)
        await shot("6g_rts")
    quit()
