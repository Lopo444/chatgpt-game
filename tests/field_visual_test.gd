extends SceneTree

var failed := false

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, reason: String) -> void:
    if not condition:
        failed = true
        printerr(reason)

func run() -> void:
    var registry := AssetRegistry.new()
    check(registry.load_manifest().is_empty(), "invalid manifest")
    for id in registry.by_id:
        var scene := registry.resolve_scene(id)
        check(scene != null and registry.valid_sockets(scene,registry.record(id)),str(id))
        if id == "f22a":
            var jet := scene.instantiate()
            check(not jet.get_node("Model/f22a/collision").visible,"visible collision hull")
            jet.free()
    for group in registry.manifest.support_visuals.values():
        for key in group:
            var support := registry.local_scene(key)
            if support:
                check(registry.valid_sockets(support,{"id":key,"required_sockets":["Muzzle","CameraFocus","SelectionAnchor"]}),key)
    var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    root.add_child(field)
    field.set_physics_process(false)
    var kinds := {}
    for u in field.units:
        var visual = u.presentation
        check(visual != null,"missing visual")
        if visual == null or u.kind in kinds:
            continue
        kinds[u.kind] = true
        var pos: Vector3 = u.global_position
        visual.advance(Vector3.FORWARD*3,0.1)
        if u.kind == "vehicle":
            var shot: Vector3 = visual.shot_origin(pos + Vector3.RIGHT*30)
            var target := pos + Vector3.RIGHT*30
            var aim: Vector3 = -visual.gun.global_basis.z.normalized()
            check(shot.x > pos.x+5 and aim.dot(shot.direction_to(target)) > 0.9999,"turret muzzle")
            check(shot.is_equal_approx(visual.muzzle.global_position),"tracer socket")
            var high: Vector3 = visual.shot_origin(pos + Vector3(30,8,0))
            check(high.y > shot.y and visual.gun.rotation.x > 0,"gun elevation")
        elif visual.player:
            check(visual.player.current_animation==("ops/march" if visual.motion else "walk"),"walking cycle")
            visual.advance(Vector3.FORWARD*5,0.1)
            check(visual.player.current_animation==("ops/run" if visual.motion else "sprint"),"running cycle")
            visual.advance(Vector3.ZERO,0.1)
            check(visual.player.current_animation==("ops/ready" if visual.motion else "idle") and visual.can_fall(),"animation set")
        else:
            check(visual.left.rotation.x * visual.right.rotation.x < 0,"stride")
            visual.advance(Vector3.ZERO,0.1)
            check(is_zero_approx(visual.left.rotation.x),"idle")
        check(pos.is_equal_approx(u.global_position),"visual moved simulation")
    check(kinds.size()==2,"missing ground class")
    var found := false
    for obstacle in field.obstacles:
        if not obstacle.has("garrison") or not obstacle.node.has_node("temperate_small_building"):
            continue
        found = true
        var slots = obstacle.garrison
        check(slots.entrances.size()==2 and slots.openings.size()==4,"structure sockets")
        check((obstacle.node.basis.inverse()*slots.entrances[0]).z > obstacle.node.find_children("*","CollisionShape3D",false,false)[0].shape.size.z/2,"door inside")
        break
    check(found,"missing generated house")
    var rifle = field.units.filter(func(u): return u.kind=="infantry" and u.team==0)[0]
    var enemy = field.units.filter(func(u): return u.team==1)[0]
    rifle._fire(enemy,field)
    check(not field.tracers.is_empty(),"missing tracer")
    var view = rifle.presentation
    var falls: bool = view.can_fall()
    rifle.take_hit(rifle.max_hp+1)
    check(not rifle.alive and rifle.collision_layer==0,"death collision")
    if falls:
        check(view.player.current_animation=="fall" and not view.flag.visible,"death animation")
    field.free()
    if not failed:
        print("Field visual tests passed.")
    quit(int(failed))
