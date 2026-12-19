extends "res://tools/land_capture.gd"
## The ops clips don't reset scale. Repeated IK used to stretch hand and
## finger skin even when every individual transform was still finite.
const DT := 1./60.
const SPEED := [0.,1.8,4.2,6.3,1.6,.95]

func verify_pose(m) -> bool:
    var rig: Skeleton3D = m.rig
    for bone in rig.get_bone_count():
        var rest := rig.get_bone_rest(bone)
        var pose := rig.get_bone_global_pose(bone)
        var drift := rig.get_bone_pose_scale(bone).distance_to(rest.basis.get_scale())
        if drift>.0001 or not pose.is_finite() or pose.origin.length()>2.6:
            printerr(rig.get_bone_name(bone)," scale drift ",drift," pose ",pose)
            return false
        if bone!=m.feet.hips and rig.get_bone_pose_position(bone).distance_to(rest.origin)>.0001:
            printerr("Changed link length ",rig.get_bone_name(bone))
            return false
    return m.weapon.get_parent()==rig.get_parent() and m.weapon.transform.is_finite()

func run():
    level("temperate",442217,"local")
    var units = f.units.filter(func(a):return a.kind=="infantry" and a.team==0)
    if not units[0].presentation.motion:
        print("Skin stability requires the detailed Phase 4 rig")
        quit()
        return
    var images := "capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
    var p := Vector3(20,0,23)
    p.y = f.terrain_height_at(p)
    var near := p+Vector3(0,4,8)
    camera(near,p)
    var rigs := {}
    for j in SPEED.size():
        var u = units[j]
        place(u,p+Vector3.RIGHT*(j-2.5)*1.85)
        var m = u.presentation.motion
        assert(not rigs.has(m.rig) and not rigs.has(m.feet))
        rigs[m.rig] = true
        rigs[m.feet] = true
        if j%2:
            u.kit.cycle()
            u.apply_weapon()
        u.set_posture(maxi(0,j-3))
        u.kit.fire.aiming = j<3
    if images:
        await RenderingServer.frame_post_draw
    for i in 520:
        if i==180:
            f.damage.crater(f,p+Vector3.RIGHT*2.)
        if i==372:
            camera(p+Vector3(0,130,15),p)
        if i==412:
            camera(near,p)
        for j in SPEED.size():
            var u = units[j]
            var v = u.presentation
            var m = v.motion
            v.player.active = i<394 or i>=400
            if i==255 and j<2:
                var fired: bool = u.begin_shot()
                assert(fired)
            if i==272 and j<2:
                var reloading: bool = u.kit.reload_weapon()
                assert(reloading)
            u.kit.advance(DT)
            var velocity: Vector3 = Vector3.BACK.rotated(Vector3.UP,.9*sin(i*.04) if j==2 else 0.)*SPEED[j]
            u.position.y = f.terrain_height_at(u.position)+.08
            v.advance(velocity,DT)
            if i%8==0 or i in [393,400,412,519]:
                if not verify_pose(m):
                    printerr("Soldier ",j," sample ",i," ",v.player.current_animation)
                    quit(1)
                    return
                assert(m.handgun==(j%2==1))
            if i==393:
                assert(not m.close_pose and m.feet.influence==0.)
            if i==519 and j<4:
                assert(m.close_pose and m.feet.influence>.95)
        if images and i in [340,519]:
            await shot("61reload" if i==340 else "61rts",3)
    if images:
        var observer = units[SPEED.size()]
        place(observer,p+Vector3(0,0,5.5))
        f.hud.select_all(observer)
        f.orders.command(KEY_V)
        f.orders.yaw = 0.
        f.orders.pitch = -.13
        f.orders.camera_step(.5)
        assert(f.orders.first_person and f.orders.actor==observer)
        await shot("61fps",3)
        f.orders.leave()
    print("Skin stability passed, six independent rigs over 520 samples including LOD and re-entry.")
    quit()
