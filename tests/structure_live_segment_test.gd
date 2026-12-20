extends SceneTree
const SEGMENT := preload("res://src/tactical/generation/structure_live_segment.gd")
const Q := preload("res://src/tactical/generation/structure_panel_obstruction.gd")
const LAYER := 1<<20
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr(message)

func box(parent: Node, where: Vector3, layer: int) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.collision_layer = layer
    var hitbox := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3.ONE
    hitbox.shape = shape
    body.add_child(hitbox)
    parent.add_child(body)
    body.position = where
    return body

func run() -> void:
    var anchor := box(root,Vector3(40.,3.,60.),LAYER)
    anchor.rotation.y = .73
    var child := box(anchor,Vector3(2.,0.,0.),LAYER)
    var bounds := AABB(Vector3(-.5,-.5,-.5),Vector3(3.,1.,1.))
    var pose := anchor.global_transform
    var a := pose*Vector3(2.,0.,-2.)
    var b := pose*Vector3(2.,0.,2.)
    await process_frame
    expect(SEGMENT.query(anchor,pose,bounds,LAYER,a,b).state==Q.State.INVALID,
        "Out-of-physics queries decline to established fallback")
    await physics_frame
    await physics_frame
    var hit := SEGMENT.query(anchor,pose,bounds,LAYER,a,b)
    expect(hit.state==Q.State.HIT and absf(hit.distance-1.5)<.0002,
        "Rotated child inside the same canonical body reports the nearest distance")
    expect(SEGMENT.query(anchor,pose,bounds,LAYER,a,a).state==Q.State.INVALID,
        "Degenerate segment does not become a safe opening")
    expect(SEGMENT.query(anchor,pose,bounds,LAYER,a+Vector3.UP*2.,b+Vector3.UP*2.).state==Q.State.MISS,
        "The broad bounds reject an unrelated path before the physics query")
    child.collision_layer = 0
    await physics_frame
    expect(SEGMENT.query(anchor,pose,bounds,LAYER,a,b).state==Q.State.MISS,
        "A real deactivated child creates an actual opening")
    child.collision_layer = LAYER
    var foreign := box(root,pose*Vector3(2.,0.,-1.),LAYER)
    await physics_frame
    await physics_frame
    expect(SEGMENT.query(anchor,pose,bounds,LAYER,a,b).state==Q.State.INVALID,
        "Another static body on the same layer cannot generate this lot's hit")
    foreign.free()
    anchor.rotation.y += .08
    expect(SEGMENT.query(anchor,pose,bounds,LAYER,a,b).state==Q.State.INVALID,
        "Changing the certified lot transform returns the original fallback")
    anchor.free()
    print("Scoped live shape segment failures=",failures)
    quit(int(failures>0))
