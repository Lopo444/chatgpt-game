extends SceneTree
const Kit = preload("res://src/tactical/loadout.gd")
const Scene = preload("res://scenes/tactical/rts_demo.tscn")
var failed := false

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, message: String) -> void:
    if not condition:
        failed = true
        printerr(message)

func run() -> void:
    var field = Scene.instantiate()
    field.map_size = "medium"
    root.add_child(field)
    var detailed := OS.get_environment("FIELD_PORTABLE")!="1" and FileAccess.file_exists("res://assets/local_detail/abrams.tscn")
    for team in 2:
        var tanks = field.units.filter(func(u): return u.kind=="vehicle" and u.team==team)
        var guard = tanks.filter(func(u): return u.kit.variant=="guard")[0]
        var line = tanks.filter(func(u): return u.kit.variant=="line")[0]
        var kit = guard.kit
        var v = guard.presentation
        check(kit.spec.armor>line.kit.spec.armor and kit.package.pace<1.,"Guard tradeoff")
        check(kit.pools==line.kit.pools and kit.spec.arms==line.kit.spec.arms,"Supply unchanged")
        var forward := Vector3.FORWARD.rotated(Vector3.UP,kit.facing)
        guard.possessed = true
        guard.aim_point = guard.position+Vector3.RIGHT*12+Vector3.UP*4
        if detailed:
            check(v.finish.model==kit.family.models[team],"Family binding")
            check(v.finish.panels.visible and not line.presentation.finish.panels.visible,"Guard panels")
            var before: float = v.turret.rotation.y
            v.advance(Vector3.ZERO,.05)
            var arc := absf(angle_difference(before,v.turret.rotation.y))
            check(arc>0 and arc<=kit.family.traverse*.05+.001,"Bounded traverse")
            check(v.gun.rotation.x>0 and v.gun.rotation.x<=kit.family.elevation*.05+.001,"Bounded pitch")
        for i in 2:
            guard.take_hit(guard.max_hp*.08,Vector3.RIGHT,false)
            guard.take_hit(guard.max_hp*.08,forward,false)
        var ammo = kit.pools.duplicate(true)
        check(kit.immobilized() and kit.jammed(),"Repeated damage")
        check(not guard.begin_shot() and kit.pools==ammo and guard.shots_fired==0,"Jammed gun debited")
        var start: Vector3 = guard.position
        var route: Array[Vector3] = [start+forward*24]
        guard.order_move(route)
        guard.tick(.05,field.units,field.navigation.grids.vehicle,field.obstacles,field.battlefield_half,field)
        check(guard.position==start and guard.velocity.is_zero_approx(),"Disabled movement")
        var record = JSON.parse_string(JSON.stringify(kit.snapshot()))
        check(Kit.valid(record,kit.item),"Snapshot rejected")
        var restored = Kit.new(kit.item)
        restored.restore(record)
        check(restored.failures==kit.failures and restored.variant==kit.variant,"Lost state")
        check(restored.repair() and not restored.immobilized() and restored.jammed() and not restored.repair(),"Repair budget")
        record.failures = 16
        check(not Kit.valid(record,kit.item),"Invalid failure mask")
        record.erase("failures")
        record.erase("package")
        check(Kit.valid(record,kit.item),"Legacy save")
        restored.restore(record)
        check(restored.variant=="line" and restored.failures==0,"Legacy defaults")
        record.package = "observer"
        check(not Kit.valid(record,kit.item),"Wrong family accepted")
        var engine = Kit.new(kit.item)
        for i in 2:
            engine.damage_component(-1.)
        check(engine.failures==Kit.ENGINE,"Engine fault")
    var operator = field.units.filter(func(u):return u.kit.variant=="observer")[0]
    check(operator.cooldown>operator.primary.cooldown,"Optic handling")
    var motion = operator.presentation.motion
    if motion:
        check(motion.optic.visible and motion.port.get_parent()==motion.weapon,"Observer sockets")
    operator.kit.cycle()
    operator.apply_weapon()
    if motion:
        check(not motion.optic.visible and motion.weapon.mesh!=motion.original,"Stowed rifle")
    check(operator.begin_shot() and operator.kit.rounds()[0]==7 and operator.kit.pools.service_rifle[0]==20,"Weapon pools")
    var snap = field.snapshot_field()
    field.free()
    field = Scene.instantiate()
    field.map_size = "medium"
    root.add_child(field)
    field.restore_field(snap)
    check(field.units.any(func(u):return u.kit.variant=="guard" and u.kit.jammed() and u.kit.immobilized()),"Field damage restore")
    check(field.units.any(func(u):return u.kit.variant=="observer" and u.kit.slot==1 and u.kit.rounds()[0]==7),"Field loadout restore")
    field.free()
    if not failed:
        print("Equipment tests passed.")
    quit(int(failed))
