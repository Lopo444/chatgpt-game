extends SceneTree

const FURNISH := preload("res://src/tactical/generation/rural_room_layout.gd")
const COLLISION := preload("res://src/tactical/generation/rural_room_furniture_collision.gd")
const PROFILE := preload("res://src/tactical/generation/structure_collision_profile.gd")
const SEEDS := [0,1,4]
const SIZES := [Vector2(5.5,5.5),Vector2(7.35,8.25),Vector2(12.74,13.62),Vector2(16.,16.)]
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr(message)

func run() -> void:
    var tested := 0
    for variant in 3:
        for size: Vector2 in SIZES:
            var plan := FURNISH.furnish(size,SEEDS[variant],Vector2.ZERO)
            var boxes := COLLISION.compile(plan)
            var want: int = 26 if variant==0 else 25
            check(plan.variant==variant and boxes.size()==want,"Exact detached recipe count: %s %s"%[variant,size])
            check(boxes==COLLISION.compile(plan.duplicate(true)),"Stable descriptors and order")
            if boxes.is_empty():
                continue
            tested+=1
            match_mesh(plan,boxes)
        await prove_physics(variant)
    var extra := {}
    check(COLLISION.compile(extra).is_empty(),"Missing plan rejected")
    var bad := FURNISH.furnish(Vector2(8.,8.),SEEDS[0],Vector2.ZERO)
    bad.props[0].center.x = 0.
    check(COLLISION.compile(bad).is_empty(),"Forged blocking table rejected as a whole")
    bad = FURNISH.furnish(Vector2(8.,8.),SEEDS[1],Vector2.ZERO)
    bad.props.append(FURNISH.part("future_prop",Vector2(2.,2.),Vector2.ONE))
    check(COLLISION.compile(bad).is_empty(),"Unknown prop rejected as a whole")
    bad = FURNISH.furnish(Vector2(8.,8.),SEEDS[2],Vector2.ZERO)
    bad.props[1].front = false
    check(COLLISION.compile(bad).is_empty(),"Unsupported furniture shape rejected")
    bad = FURNISH.furnish(Vector2(8.,8.),SEEDS[2],Vector2.ZERO)
    bad.aisle.size.x = 1.39
    check(COLLISION.compile(bad).is_empty(),"Incomplete aisle contract rejected")
    check(COLLISION.compile(FURNISH.furnish(Vector2(16.1,8.),SEEDS[0],Vector2.ZERO)).is_empty(),"Over-limit plan rejected")
    var nonzero := FURNISH.furnish(Vector2(7.4,8.2),493,Vector2(49.25,-124.75))
    check(not COLLISION.compile(nonzero).is_empty(),"Real quantized non-origin plan accepted")
    print("Detached rural furniture: ",tested," authored visual fits, 3 room capsule traversals; failures=",failures)
    quit(int(failures>0))

func match_mesh(plan: Dictionary, boxes: Array[Dictionary]) -> void:
    var mesh := FURNISH.mesh_for(plan)
    var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    for row in boxes:
        var c: Vector3 = row.center+Vector3.UP*COLLISION.VISUAL_FLOOR_Y
        var half: Vector3 = row.size*.5
        var footprint := Rect2(Vector2(c.x,c.z)-Vector2(half.x,half.z),Vector2(half.x,half.z)*2.)
        check(not plan.aisle.intersects(footprint),"Generated prop never overlaps 1.4 m aisle")
        for i in 8:
            var corner := c+half*Vector3(-1. if i&1==0 else 1.,-1. if i&2==0 else 1.,-1. if i&4==0 else 1.)
            var present := false
            for vertex in vertices:
                if vertex.distance_squared_to(corner)<.00002*.00002:
                    present = true
                    break
            check(present,"Exact rendered corner at %s in %s: %s"%[row.id,plan.id,corner])

func prove_physics(variant: int) -> void:
    var dims := Vector3(7.35,3.2,8.25)
    var plan := FURNISH.furnish(Vector2(dims.x,dims.z),SEEDS[variant],Vector2.ZERO)
    var extras := COLLISION.compile(plan)
    var front := {"id":"front_entry","kind":"door","face":"front","rect":Rect2(-.7,0.,1.4,2.53)}
    var back := {"id":"back_entry","kind":"door","face":"back","rect":Rect2(-.7,0.,1.4,2.53)}
    var shell := PROFILE.build(PROFILE.compile(dims,.24,[front,back],.24,0.,extras),1,0,false)
    check(shell!=null,"Existing shell compiler plugs in extra boxes "+plan.id)
    if not shell:
        return
    root.add_child(shell)
    shell.global_position=Vector3(30.*variant,2.+variant,-15.*variant)
    shell.rotation.y=[.0,.47,1.19][variant]
    var actor := CharacterBody3D.new()
    actor.collision_mask=1
    actor.collision_layer=2
    var capsule := CapsuleShape3D.new()
    capsule.radius=.55
    capsule.height=2.20
    var shape := CollisionShape3D.new()
    shape.shape=capsule
    shape.position.y=1.2
    actor.add_child(shape)
    root.add_child(actor)
    actor.global_position=shell.to_global(Vector3(0.,.01,dims.z*.5+.83))
    await physics_frame
    await physics_frame
    var direction := -shell.global_basis.z*.08
    var clear := true
    for i in 126:
        if actor.move_and_collide(direction):
            clear=false
            break
    check(clear and shell.to_local(actor.global_position).z < -dims.z*.5-.4,"Continuous front to back capsule passage: "+plan.id)
    for i in 126:
        if actor.move_and_collide(-direction):
            clear=false
            break
    check(clear and shell.to_local(actor.global_position).z > dims.z*.5+.65,"Continuous reversed passage: "+plan.id)
    # Actual table collision from the center aisle at the fully rotated pose.
    var table_z: float=plan.props[0].center.y
    actor.global_position=shell.to_global(Vector3(0.,.01,table_z))
    var impulse := shell.global_basis.x*(3. if plan.props[0].center.x>0. else -3.)
    var hit := actor.move_and_collide(impulse)
    var tag := ""
    if hit and hit.get_collider()==shell:
        var index := shell.shape_find_owner(hit.get_collider_shape_index())
        tag = str(shell.shape_owner_get_owner(index).get_meta("id",""))
    check(tag.contains(":table:"),"Capsule hits authored table not invisible blocker: "+plan.id+" "+tag)
    var table_x: float=plan.props[0].center.x
    var under_table := PhysicsRayQueryParameters3D.create(
        shell.to_global(Vector3(table_x,.22,table_z-.85)),
        shell.to_global(Vector3(table_x,.22,table_z+.85)),1)
    check(shell.get_world_3d().direct_space_state.intersect_ray(under_table).is_empty(),
        "No invisible solid volume under the table: "+plan.id)
    print(plan.id," shapes=",extras.size()," yaw=",shell.rotation.y," actual table hit=",tag)
    actor.free()
    shell.free()
