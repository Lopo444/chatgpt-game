extends SceneTree
const Kit = preload("res://src/tactical/loadout.gd")
const Scene = preload("res://scenes/tactical/rts_demo.tscn")
const Carriers = preload("res://src/tactical/carriers.gd")
var failed := false
var field

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        printerr(message)

func step(u, frames: int) -> void:
    for i in frames:
        u.tick(1./60,[],field.navigation.grids.vehicle,field.obstacles,field.battlefield_half,field)
        u.presentation.advance(u.velocity,1./60)

func setup() -> void:
    field = Scene.instantiate()
    field.map_size = "medium"
    root.add_child(field)
    field.set_physics_process(false)
    field.set_process(false)

func run() -> void:
    setup()
    var tank = field.units.filter(func(u):return u.kind=="vehicle" and u.team==0 and u.kit.variant=="line")[0]
    var guard = field.units.filter(func(u):return u.kind=="vehicle" and u.team==0 and u.kit.variant=="guard")[0]
    var id: int = tank.tactical_id
    var rider = field.units[0]
    var s = tank.kit.vehicle
    var v = tank.presentation
    var detailed := OS.get_environment("FIELD_PORTABLE")!="1" and ResourceLoader.exists("res://assets/local_detail/mechanics/".path_join("abrams.res"))
    var sight = guard.kit.vehicle
    sight.aim(guard.kit,guard.position,guard.position+Vector3.RIGHT*24,.1)
    var rate: float = absf(sight.yaw)
    sight.yaw = 0.
    sight.casualty(2)
    sight.aim(guard.kit,guard.position,guard.position+Vector3.RIGHT*24,.1)
    check(rate>guard.kit.family.traverse*.1 and absf(sight.yaw)<rate,"Commander and Guard sight")
    var level: float = s.drive(tank.kit,0.,10.,40.,0.,.2)
    check(guard.kit.vehicle.drive(guard.kit,0.,10.,40.,0.,.2)<level,"Guard inertia")
    s.speed = 0.
    check(s.drive(tank.kit,0.,10.,40.,.21,.2)<level,"Uphill traction")
    s.speed = 0.
    field.camera.position = tank.position+Vector3(6,4,3)
    field.hud.select_all(tank)
    field.orders.command(KEY_1)
    var at: Vector3 = tank.position
    tank.move_goal = at+Vector3.FORWARD*20
    step(tank,5)
    check(s.crew[0]==0 and tank.position==at,"Absent driver")
    tank.move_goal = at
    rider.position = at+Vector3.RIGHT*3.3
    field.orders.command(KEY_N)
    check(s.crew[0]==rider.tactical_id and not rider.deployed() and rider.carrier==id,"Roster assignment")
    s.roll(0.,.4)
    v.advance(Vector3.ZERO,.8)
    check(s.travel.x<0 and is_equal_approx(s.travel.x,-s.travel.y),"Pivot direction")
    if detailed:
        var gear = v.gear
        check(gear.wheels.size()==18 and gear.near and gear.hatch.rotation.x>1.,"Wheel and hatch cache")
        var belt: float = v.treads[0].uv1_offset.y
        var axle: Basis = gear.wheels[0].basis
        v.advance(Vector3.ZERO,.3)
        check(v.treads[0].uv1_offset.y==belt and gear.wheels[0].basis==axle,"Motion at rest")
        s.roll(.25,0.)
        v.advance(Vector3.FORWARD,.25)
        check(v.treads[0].uv1_offset.y!=belt and gear.wheels[0].basis!=axle,"Belt and wheel phase")
        s.spring = true
        var height: float = v.get_child(0).position.y
        v.advance(Vector3.ZERO,.3)
        check(v.get_child(0).position.y<height-.01,"Suspension collapse")
        s.spring = false
    var snap = field.snapshot_field()
    var counters = field.units.map(func(u):return {"kind":u.kind,"item":u.kit.item})
    var rows = snap.units.duplicate(true)
    check(Carriers.valid(rows,counters,{},rows.size(),rows.size()),"Valid crew rejected")
    rows[0].carrier = 0
    check(not Carriers.valid(rows,counters,{},rows.size(),rows.size()),"Missing rider link")
    var record = tank.kit.snapshot()
    record.vehicle.crew[1] = rider.tactical_id
    check(not Kit.valid(record,tank.kit.item),"Duplicate personnel")
    var distances: Vector2 = s.travel
    field.free()
    setup()
    field.restore_field(snap)
    rider = field.units[0]
    tank = field.units[id-1]
    s = tank.kit.vehicle
    v = tank.presentation
    check(s.cover_open and s.travel==distances and s.crew[0]==1 and rider.carrier==id,"Crew restore")
    field.hud.select_all(tank)
    field.orders.command(KEY_O)
    check(rider.deployed() and rider.visible and rider.position.distance_to(tank.position)>=4.9 and s.crew[0]==0,"Safe exit")
    field.orders.command(KEY_1)
    tank.possessed = true
    tank.trigger = true
    tank.aim_point = tank.position+Vector3(21.,5.,-25.)
    var ammo = tank.kit.pools.duplicate(true)
    step(tank,1)
    check(s.yaw<0 and absf(s.yaw)<.1 and s.pitch>0 and tank.kit.pools==ammo,"Premature fire or instant slew")
    field.orders.command(KEY_2)
    step(tank,70)
    check(tank.shots_fired==0,"No gunner")
    field.orders.command(KEY_2)
    step(tank,75)
    check(tank.shots_fired==1 and tank.kit.pools!=ammo,"Aligned fire")
    field.orders.command(KEY_4)
    tank.kit.reload_weapon()
    var delay: float = tank.kit.remaining
    tank.kit.advance(2.)
    check(delay>0. and delay==tank.kit.remaining,"Absent loader")
    field.orders.command(KEY_4)
    tank.kit.advance(.1)
    check(delay>tank.kit.remaining,"Loader return")
    if detailed:
        var rest: Vector3 = v.gun.position
        v.recoil.custom_step(.035)
        check(v.gun.position.distance_to(rest)>.01,"Recoil")
    tank.trigger = false
    tank.move_goal = tank.position+Vector3.FORWARD*24
    at = tank.position
    step(tank,60)
    check(tank.position.distance_to(at)<2.1 and s.speed<=3.51 and s.travel.x>distances.x,"Fixed step displacement")
    var rolling: float = s.speed
    s.braking = true
    step(tank,1)
    check(s.speed>0 and s.speed<rolling,"Gradual braking")
    step(tank,40)
    check(is_zero_approx(s.speed),"Failed to stop")
    s.braking = false
    tank.move_goal = tank.position
    step(tank,2)
    tank.possessed = false
    rider.position = tank.position+Vector3.RIGHT*3.2
    field.orders.command(KEY_N)
    s.cover_open = false
    tank.take_hit(tank.max_hp*.25,Vector3.BACK,false)
    check(not rider.alive and rider.carrier==0 and s.crew[0]==0,"Crew casualty")
    tank.take_hit(tank.max_hp*.08,Vector3.BACK,false)
    check(tank.kit.immobilized() and tank.kit.repair() and not tank.kit.immobilized() and not tank.kit.repair(),"Spare budget")
    field._spawn_unit(0,"vehicle",tank.position+Vector3.RIGHT*15,"dragoon")
    var truck = field.units.back()
    field.camera.position = truck.position+Vector3(7,3,2)
    truck.kit.vehicle.roll(1.,.2)
    truck.kit.vehicle.active = true
    truck.presentation.advance(Vector3.FORWARD,.2)
    if detailed:
        check(truck.presentation.gear.wheels.size()==8 and truck.presentation.gear.wheels[0].basis!=Basis.IDENTITY,"Wheeled drive")
    for i in 2:
        truck.take_hit(truck.max_hp*.08,Vector3.RIGHT,false)
    check(truck.kit.vehicle.wheel>=0 and truck.kit.repair() and truck.kit.vehicle.wheel<0,"Wheel repair")
    field.free()
    if not failed:
        print("Vehicle tests passed.")
    quit(int(failed))
