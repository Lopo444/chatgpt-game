extends SceneTree
const Demo = preload("res://scenes/tactical/rts_demo.tscn")
const Entry = preload("res://src/tactical/entry_zone.gd")
var failed := false

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        printerr(message)

func scene():
    var field = Demo.instantiate()
    field.map_size = "medium"
    root.add_child(field)
    field.set_physics_process(false)
    field.set_process(false)
    return field

func spacing(f) -> void:
    for i in f.units.size():
        var u = f.units[i]
        check(Entry.clear(f,u.position,u.kind),"Site obstructed")
        check(not f.navigation.grids[u.kind].is_point_solid(f.navigation.to_cell(u.position)),"Grid blocked")
        for j in i:
            var v = f.units[j]
            var distance := (Vector2(u.position.x,u.position.z)-Vector2(v.position.x,v.position.z)).length()
            check(distance>=(8 if u.kind!=v.kind else (16 if u.kind=="vehicle" else 4)),"Deployment spacing")

func run() -> void:
    var f = scene()
    var g = scene()
    spacing(f)
    f.remains.limit = 2
    for i in [0,2,4]:
        f.units[i].take_hit(500,Vector3.LEFT)
    var r = f.remains
    check(r.bodies.size()==2 and r.bodies[0].id==3,"Oldest body eviction")
    f._step_field(100)
    check(r.clock==0.,"Paused body clock")
    r.advance(300.)
    check(r.bodies.size()==2 and r.falling.is_empty() and r.bodies[0].view.visible,"Frozen poses")
    check(g.remains.bodies.is_empty() and g.units[0].alive,"Concurrent field isolation")
    var snap = f.snapshot_field()
    g.restore_field(snap)
    check(g.remains.bodies.size()==2 and not g.units[0].alive and g.remains.bodies[0].id==3,"Body restore")
    g.remains.advance(299.)
    check(g.remains.bodies.size()==2,"Body expired early")
    g.remains.advance(1.)
    g.remains.advance(.1)
    g.remains.advance(1.)
    check(g.remains.bodies.is_empty() and g.remains.sinking.is_empty() and r.bodies.size()==2,"Lifetime or cross-field cleanup")
    check(g.statistics.losses[0]==3 and f.statistics.losses[0]==3 and g.units.size()==f.units.size(),"Casualty conservation")
    g.free()
    f.free()
    f = scene()
    var n: int = f.units.size()
    f.paused = false
    f.objectives.command_points[0] = 300
    var grid = f.navigation.grids.vehicle
    grid.fill_solid_region(grid.region,true)
    f._reinforce()
    check(f.units.size()==n and f.objectives.command_points[0]==300,"Blocked wave spent resources")
    check(f.purchase("Armor","Single vehicle"),"Dispatch")
    f._deliver(100.)
    check(f.units.size()==n and not f.dispatch.is_empty(),"Blocked purchase dropped")
    f.navigation.rebuild(f.obstacles)
    f._deliver(2.)
    f._reinforce()
    check(f.dispatch.is_empty() and f.units.size()==n+1+f.catalog.wave.infantry+f.catalog.wave.vehicles,"Wave retry")
    spacing(f)
    var tank = f.units[32]
    var enemy = f.units[33]
    var p: Vector3 = tank.position+Vector3(3,0,-25)
    p.y = f.terrain_height_at(p)
    f.camera.position = p+Vector3(6,4,6)
    tank.kit.vehicle.aim(tank.kit,tank.position,p,4.)
    tank.fire_at_point(p,f,f.obstacles)
    var event = f.tracers.back()
    check(event.surface=="soil" and event.end.distance_to(p)<.02,"Terrain endpoint")
    f._clean_tracers(event.life*.9)
    check(f.effects.live.is_empty(),"Early impact")
    f._clean_tracers(.1)
    check(f.effects.live.any(func(e):return e.node.position.distance_to(p)<.02),"Ground burst missing")
    f.effects.advance(10.)
    tank.kit.advance(10.)
    tank.cooldown_left = 0.
    enemy.position = p
    tank.kit.vehicle.aim(tank.kit,tank.position,p+Vector3.UP*1.5,4.)
    for value in range(1,500):
        tank.rng.seed = value
        if tank.rng.randf()<.035:
            tank.rng.seed = value
            break
    var expected: float = enemy.hp-tank.impact_against(enemy)
    var ammo: int = tank.kit.rounds()[1]
    tank._fire(enemy,f)
    event = f.tracers.back()
    check(event.surface=="armor" and event.end.z>p.z+1. and f.effects.live.is_empty(),"Armor contact")
    f._clean_tracers(.25)
    check(f.effects.live.any(func(e):return e.node.position.distance_to(event.end)<.001),"Impact and tracer disagree")
    f._clean_tracers(.25)
    for i in 32:
        f.effects.shell_hit(p,"armor",Vector3.BACK,false)
    check(is_equal_approx(enemy.hp,expected) and tank.shots_fired==2 and tank.kit.rounds()==[0,ammo],"Duplicate damage or ammunition")
    check(f.effects.live.size()<=96,"Effect cap")
    f.effects.advance(10.)
    check(f.effects.live.is_empty() and f.effects.pool.size()<=96,"Effects leaked")
    f.free()
    if not failed:
        print("Field quality tests passed.")
    quit(int(failed))
