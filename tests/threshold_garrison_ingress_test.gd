extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ENTRY := preload("res://src/tactical/entry_zone.gd")
var errors := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    if not ok:
        errors += 1
        printerr(label)

func place(f, u: TacticalUnit, p: Vector3) -> void:
    p.y=f.terrain_height_at(p)+.08
    u.position=p
    u.move_goal=p
    u.last_position=p

func run() -> void:
    for seed in [81214,81213]:
        await witness(seed)
    print("THRESHOLD ingress errors=",errors)
    quit(int(errors!=0))

func witness(seed: int) -> void:
    var f = FIELD.instantiate()
    f.map_seed=seed
    f.map_size="local"
    f.strategic_region_metadata=""
    root.add_child(f)
    f.set_process(false)
    f.set_physics_process(false)
    await physics_frame
    await physics_frame
    var index := -1
    var item: Dictionary = {}
    for i in f.obstacles.size():
        var candidate: Dictionary = f.obstacles[i]
        if not candidate.has("garrison") or candidate.garrison.entrances.size()<2:
            continue
        var good := true
        for d in [0,1]:
            var p: Vector3 = f.doorway_point(candidate,d)
            good = good and maxf(absf(p.x),absf(p.z))<f.battlefield_half-25. and ENTRY.clear(f,p,"infantry")
        if good:
            index=i
            item=candidate
            break
    expect(index>=0,"A normal generated building has two testable approaches")
    if index<0:
        f.queue_free()
        return
    var u: TacticalUnit = f.units.filter(func(unit): return unit.team==0 and unit.kind=="infantry" and unit.deployed())[0]
    var center: Vector3 = item.position
    var door1: Vector3 = f.doorway_point(item,1)
    var outward := door1-center
    outward.y=0.
    outward=outward.normalized()
    place(f,u,door1+outward*6.)
    f.damage_structure(index,75,false)
    await physics_frame
    await physics_frame
    expect(item.garrison.blocked==0,"Production damage leaves the alternate authored approach")
    f.hud.select_group([u])
    f.camera.global_position=center+Vector3.UP*45.
    f.camera.look_at(center,Vector3.FORWARD)
    var command := InputEventKey.new()
    command.keycode=KEY_B
    command.pressed=true
    f._unhandled_input(command)
    var click := InputEventMouseButton.new()
    click.button_index=MOUSE_BUTTON_RIGHT
    click.pressed=true
    click.position=f.camera.unproject_position(center+Vector3.UP*3.)
    f._unhandled_input(click)
    var accepted: bool = u.shelter==index
    expect(accepted and u.doorway==1 and not u.seated,"Damage to door 0 must not refuse clear door 1")
    if not accepted:
        # Reserve the existing alternate only to isolate the runtime arrival
        # failure even on a baseline that already failed door selection.
        expect(f.reserve_slot(index,u.tactical_id-1,1),"Alternate fixture reservation")
        u.shelter=index
        u.doorway=1
    var slab := StaticBody3D.new()
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size=Vector3(.065,2.8,2.1)
    shape.shape=box
    slab.add_child(shape)
    f.add_child(slab)
    slab.position=door1+outward*1.4+Vector3.UP*1.3
    slab.rotation.y=atan2(-outward.z,outward.x)
    place(f,u,door1+outward*2.85)
    await physics_frame
    await physics_frame
    var query := PhysicsShapeQueryParameters3D.new()
    for child in u.get_children():
        if child is CollisionShape3D and child.shape is CapsuleShape3D:
            query.shape=child.shape
            break
    query.collision_mask=1
    query.margin=.03
    var space: PhysicsDirectSpaceState3D = f.get_world_3d().direct_space_state
    for feet in [u.position,door1+Vector3.UP*.08]:
        query.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*1.2)
        expect(space.intersect_shape(query,1).is_empty(),"Thin-wall witness must have two free capsule endpoints")
    f._check_entry(u)
    var held: bool = not u.seated and item.garrison.occupants.has(u.tactical_id-1) and u.collision_layer==2
    expect(held,"Thin solid separates free actor and doorstep; do not teleport into the seating abstraction")
    slab.queue_free()
    await process_frame
    await physics_frame
    await physics_frame
    f._check_entry(u)
    expect(u.seated and u.collision_layer==0,"Open alternate approach seats through the same ordinary arrival hook")
    if accepted and held and u.seated:
        f.release_slot(u.tactical_id-1)
        place(f,u,door1+outward*6.)
        expect(f.enter_building(index,u.tactical_id-1),"Book the same approach for invalidation while traveling")
        item.garrison.blocked=1
        f._check_entry(u)
        expect(not u.seated and u.shelter<0 and not item.garrison.occupants.has(u.tactical_id-1)
            and u.collision_layer==2,"A newly invalid door cancels its pending slot without seating or teleporting")
    print("THRESHOLD seed=",seed," lot=",index," damaged_alternate=",accepted," wall_held=",held," approach_reopened=",held)
    f.queue_free()
    await process_frame
