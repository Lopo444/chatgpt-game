extends SceneTree
const Parts = preload("res://src/tactical/weapon_parts.gd")
const DT := 1./60.

func _initialize():
    run.call_deferred()

func run():
    var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    root.add_child(f)
    f.set_physics_process(false)
    var u = f.units.filter(func(a):return a.kind=="infantry" and a.team==0)[0]
    var v = u.presentation
    var m = v.motion
    if not m:
        print("Footwork requires the detailed Phase 4 rig")
        quit()
        return
    var p := Vector3(20,0,23)
    for i in range(15,60):
        p.x = i
        if f.terrain_services.route_weight(p,false)>1 and not f.obstacles.any(func(o):return o.position.distance_to(p)<o.radius+6):
            break
    f.camera.position = p+Vector3.UP*3
    var base: float = f.terrain_height_at(p)
    f.damage.crater(f,p)
    u.position = p-Vector3.RIGHT*4
    u.position.y = f.terrain_height_at(u.position)+.08
    u.possessed = true
    u.move_goal = p+Vector3.RIGHT*4
    var low := base
    var contacts := 0
    var error := 0.
    var worst := 0.
    var rig: Skeleton3D = m.rig
    for i in 360:
        u.tick(DT,[],f.navigation.grids.infantry,f.obstacles,f.battlefield_half,f)
        var pos: Vector3 = u.position
        low = minf(low,pos.y)
        v.advance(u.velocity,DT)
        assert(u.position==pos and rig.global_transform.is_finite())
        # Include the first stopped frame when the mixer cross-fades to idle.
        if u.velocity.length()<.1 and m.travel<2.:
            continue
        for j in 2:
            if not m.feet.locks[j].is_finite() or absf(pos.x-p.x)>2.9:
                continue
            var chain = m.feet.legs[j]
            var foot := rig.global_transform*rig.get_bone_global_pose(chain[2]).origin
            var toe := rig.global_transform*rig.get_bone_global_pose(chain[3]).origin
            var gap := minf(foot.y-f.terrain_height_at(foot)-.138,toe.y-f.terrain_height_at(toe)-.029)
            error += absf(gap)
            worst = maxf(worst,absf(gap))
            contacts += 1
    print("Crater locked samples ",contacts," mean abs gap ",error/maxi(contacts,1)," peak ",worst," depth ",base-low," exit ",u.position.x-p.x)
    assert(contacts>30 and error/contacts<.02 and worst<.07)
    assert(low<base-.72 and u.position.x>p.x+2.)
    u.aim_point = u.position+Vector3.FORWARD*20+Vector3.UP*1.6
    var ammo: int = u.kit.rounds()[0]
    for i in 54:
        v.advance(Vector3.RIGHT*1.9,DT)
    assert(absf(m.direction.x)>.65 and m.upper_action>.5 and u.kit.rounds()[0]==ammo)
    for pace in [4.2,6.3]:
        for i in 25:
            v.advance(Vector3.FORWARD*pace,DT)
        assert(v.player.current_animation==("ops/run" if pace<5 else "ops/dash"))
    for pistol in [false,true]:
        if pistol:
            u.kit.cycle()
            u.apply_weapon()
        for i in 48:
            v.advance(Vector3.ZERO,DT)
        var a := rig.get_bone_global_pose(m.grip).origin
        var b := rig.get_bone_global_pose(m.support).origin
        var goal: Vector3 = a+m.weapon.basis*Parts.socket(m.profile.brace)
        print("Pistol ",pistol," brace error ",b.distance_to(goal))
        assert(b.distance_to(goal)<.035)
        assert(m.handgun==pistol and (m.weapon.transform*Parts.socket(m.profile.grip)).distance_to(a)<.001)
    u.medical.state = "wounded"
    u.medical.zone = "leg"
    for i in 20:
        v.advance(Vector3.FORWARD*1.3,DT)
    assert(m.wound>.9)
    f.camera.position = u.position+Vector3.UP*130
    var samples: int = m.feet.samples
    for i in 16:
        v.advance(Vector3.ZERO,DT)
    assert(m.feet.samples==samples and not m.close_pose)
    v.fall(Vector3.BACK,1)
    assert(v.player.current_animation=="ops/low_die" and m.feet.influence==0.)
    print("Footwork, locomotion, grips, injury and LOD passed")
    quit()
