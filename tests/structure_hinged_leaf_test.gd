extends SceneTree

const LEAF := preload("res://src/tactical/generation/structure_hinged_leaf.gd")
const SPLIT := preload("res://src/tactical/generation/grade_c_door_split.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        printerr(label)

func make_mesh() -> Mesh:
    var source := BoxMesh.new()
    source.size = Vector3(1.46,2.24,.085)
    var arrays := source.surface_get_arrays(0)
    var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    for i in points.size():
        points[i] += Vector3(.73,1.12,0.)
    arrays[Mesh.ARRAY_VERTEX] = points
    var result := ArrayMesh.new()
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return result

func actor_at(frame: Node3D, location: Vector3, layer: int) -> CharacterBody3D:
    var actor := CharacterBody3D.new()
    actor.collision_layer = layer
    actor.collision_mask = 0
    var shape := CapsuleShape3D.new()
    shape.radius = .22
    shape.height = 1.7
    var collider := CollisionShape3D.new()
    collider.shape = shape
    collider.position.y = .85
    actor.add_child(collider)
    frame.add_child(actor)
    actor.position = location
    return actor

func match_pair(door: StaticBody3D, mesh: Mesh) -> bool:
    var v := door.get_node("LeafVisual") as MeshInstance3D
    var c := door.get_node("LeafCollider") as CollisionShape3D
    var bounds := mesh.get_aabb()
    return v.get_parent()==door and c.get_parent()==door and v.mesh==mesh         and v.to_global(bounds.get_center()).is_equal_approx(c.global_position)         and v.global_basis.is_equal_approx(c.global_basis)         and (c.shape as BoxShape3D).size.is_equal_approx(bounds.size)

func reaches_leaf(door: StaticBody3D, from: Vector3, to: Vector3) -> bool:
    var query := PhysicsRayQueryParameters3D.create(from,to,1)
    return door.get_world_3d().direct_space_state.intersect_ray(query).get("collider")==door

func run() -> void:
    var frame := Node3D.new()
    root.add_child(frame)
    frame.position = Vector3(66.,.8,-51.)
    frame.rotation.y = 1.15120208
    var mesh := make_mesh()
    expect(LEAF.build(null,Vector3.ZERO,-PI*.5,0.,1)==null,"Missing mesh refused")
    expect(LEAF.build(mesh,Vector3(INF,0.,0.),-PI*.5,0.,1)==null,"Nonfinite hinge refused")
    expect(LEAF.build(mesh,Vector3.ZERO,NAN,0.,1)==null,"Nonfinite angle refused")
    expect(LEAF.build(mesh,Vector3.ZERO,-PI*.5,0.,3)==null,"Composite occupancy layer cannot be a leaf layer")
    var huge := BoxMesh.new()
    huge.size = Vector3(60.,4.,.1)
    expect(LEAF.build(huge,Vector3.ZERO,-PI*.5,0.,1)==null,"Oversized leaf bounds refused")
    var door = LEAF.build(mesh,Vector3(.35,0.,-.12),-PI*.5,0.,1)
    expect(door!=null,"Modeled leaf builds")
    if not door:
        quit(1)
        return
    expect(door.try_toggle()==LEAF.Toggle.INVALID,"Detached / outside physics has no toggle")
    frame.add_child(door)
    await process_frame
    expect(door.try_toggle()==LEAF.Toggle.INVALID and door.is_open,"In-tree outside-physics input cannot toggle")
    expect(match_pair(door,mesh),"Initial visual and collider centers and bases match")
    var sweep_only_position: Vector3 = door.position+Vector3(.78,0.,.78)
    var blocker := actor_at(frame,sweep_only_position,2)
    await physics_frame
    await physics_frame
    var at: Transform3D = door.transform
    expect(door.try_toggle(8)==LEAF.Toggle.INVALID,"Unsupported occupancy layer rejected")
    expect(door.try_toggle()==LEAF.Toggle.BLOCKED and door.is_open and door.transform==at,
        "Close is blocked by friendly actor in middle of swing, not just at endpoints")
    expect(match_pair(door,mesh),"Blocked close preserves visual and collider match")
    blocker.free()
    await physics_frame
    expect(door.try_toggle()==LEAF.Toggle.CLOSED and not door.is_open and match_pair(door,mesh),
        "Clear close updates the shared hinge pose")
    await physics_frame
    var center_line: Vector3 = door.position+Vector3(.72,1.1,0.)
    var ray_a := frame.to_global(center_line+Vector3.BACK*.60)
    var ray_b := frame.to_global(center_line+Vector3.FORWARD*.60)
    expect(reaches_leaf(door,ray_a,ray_b),"Actual world collider blocks the closed leaf")
    blocker = actor_at(frame,sweep_only_position,4)
    await physics_frame
    await physics_frame
    var shut: Transform3D = door.transform
    expect(door.try_toggle()==LEAF.Toggle.BLOCKED and not door.is_open and door.transform==shut,
        "Open is blocked by enemy-layer actor occupying the swept volume")
    blocker.free()
    var non_actor := actor_at(frame,sweep_only_position,1)
    await physics_frame
    await physics_frame
    expect(door.try_toggle()==LEAF.Toggle.OPENED and door.is_open and match_pair(door,mesh),
        "Noncharacter layer does not interfere; clear open shares the hinge")
    await physics_frame
    expect(not reaches_leaf(door,ray_a,ray_b),"Actual rotated collider leaves clear passage")
    non_actor.free()
    frame.free()
    await verify_half_turn(mesh)
    await verify_grade_c_leaf()
    print("Hinged leaf failures=",failures,"; real actor sweep, open/closed physics, visual and collider share pivot")
    quit(int(failures>0))



func verify_half_turn(mesh: Mesh) -> void:
    var frame := Node3D.new()
    root.add_child(frame)
    frame.position = Vector3(71.,1.3,-43.)
    frame.rotation.y = -.64
    var door = LEAF.build(mesh,Vector3.ZERO,0.,PI,1<<19)
    expect(door!=null and door.collision_layer==(1<<19),"Reviewed dedicated layer and exact signed half-turn accepted")
    if not door:
        frame.free()
        return
    frame.add_child(door)
    var inward := actor_at(frame,Vector3(0.,0.,-.78),2)
    await physics_frame
    await physics_frame
    expect(door.try_toggle()==LEAF.Toggle.BLOCKED and door.is_open,
        "Positive half-turn uses authored inward arc, capturing its midpoint")
    inward.free()
    var outward := actor_at(frame,Vector3(0.,0.,.78),4)
    await physics_frame
    await physics_frame
    expect(door.try_toggle()==LEAF.Toggle.CLOSED and not door.is_open and match_pair(door,mesh),
        "Opposite half-turn is never sampled or occupied")
    outward.free()
    inward = actor_at(frame,Vector3(0.,0.,-.78),4)
    await physics_frame
    await physics_frame
    expect(door.try_toggle()==LEAF.Toggle.BLOCKED and not door.is_open,
        "Reopening reverses the exact signed half-turn and still checks actor occupancy")
    inward.free()
    await physics_frame
    expect(door.try_toggle()==LEAF.Toggle.OPENED and door.is_open and match_pair(door,mesh),
        "Clear servo roundtrip preserves paired transforms on dedicated layer")
    frame.free()

func verify_grade_c_leaf() -> void:
    const PATH := "res://assets/review_fixtures/kitchen/cottage_kitchen_grade_c.glb"
    var state := GLTFState.new()
    var importer := GLTFDocument.new()
    if importer.append_from_file(ProjectSettings.globalize_path(PATH),state)!=OK:
        expect(false,"Approved Grade C model unavailable")
        return
    var source := importer.generate_scene(state)
    if not source:
        expect(false,"Approved Grade C model did not instantiate")
        return
    var meshes := source.find_children("*","MeshInstance3D",true,false)
    var model := (source if source is MeshInstance3D else meshes[0]) as MeshInstance3D
    var parts := SPLIT.split(model.mesh,FileAccess.get_sha256(PATH))
    if not parts.get("ok",false):
        source.free()
        expect(false,"Exact Grade C authored leaf did not pass provenance")
        return
    var leaf_mesh: Mesh = parts.leaf
    var door = LEAF.build(leaf_mesh,parts.hinge,parts.open_yaw,parts.closed_yaw,1<<19)
    expect(door!=null,"Exact Grade C authored fitted oak AABB accepted")
    if door:
        root.add_child(door)
        await physics_frame
        expect(door.try_toggle()==LEAF.Toggle.CLOSED and match_pair(door,leaf_mesh),
            "Exact Grade C leaf closes with its source visual and physical plate")
        await physics_frame
        expect(door.try_toggle()==LEAF.Toggle.OPENED and match_pair(door,leaf_mesh),
            "Exact Grade C leaf reopens with paired plate")
        door.free()
    source.free()
