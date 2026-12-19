extends SceneTree
const PROFILE := preload("res://src/tactical/generation/structure_collision_profile.gd")
const W := Vector3(6.169789,6.783001,7.068204)
const DOOR := {"id":"door_front","face":"front","kind":"door","rect":Rect2(-.775,0.,1.55,2.48)}
const WINDOW := {"id":"window_left","face":"left","kind":"window","rect":Rect2(-1.53,1.205,1.14,1.02)}
var failures := 0
func _initialize() -> void:
    run.call_deferred()
func expect(ok:bool, label:String) -> void:
    if not ok:
        failures+=1
        printerr("FAIL ",label)
func run() -> void:
    var a:Dictionary=PROFILE.compile(W,.24,[DOOR,WINDOW])
    expect(not a.is_empty(),"Valid exact Grade C box profile")
    expect(a==PROFILE.compile(W,.24,[WINDOW,DOOR]),"Reversed authored order compiles identically")
    expect(PROFILE.compile(W,.24,[DOOR,DOOR]).is_empty(),"Duplicate authored aperture rejected")
    var outside:Dictionary=WINDOW.duplicate()
    outside.rect=Rect2(-12.,1.2,1.14,1.)
    expect(PROFILE.compile(W,.24,[outside]).is_empty(),"Out-of-face aperture rejected")
    var overlap:Dictionary=DOOR.duplicate()
    overlap.id="overlapping"
    overlap.rect=Rect2(-.2,0.,1.,2.3)
    expect(PROFILE.compile(W,.24,[DOOR,overlap]).is_empty(),"Intersections on the same plane rejected")
    var bad:Dictionary=WINDOW.duplicate()
    bad.rect=Rect2(0.,0.2,NAN,1.)
    expect(PROFILE.compile(W,.24,[bad]).is_empty(),"Nonfinite aperture rejected")
    var north:=PROFILE.build(a,1,1,false)
    var west:=PROFILE.build(a,1,1,true)
    expect(north!=null and west!=null,"Constructed open and closed static bodies")
    if not north or not west:
        quit(1)
        return
    expect(north.get_child_count()+1==west.get_child_count(),"Optional door is only additional collider")
    root.add_child(north)
    root.add_child(west)
    west.position=Vector3(14.,0.,-9.)
    west.rotation.y=PI*.5
    await physics_frame
    await physics_frame
    var space:=root.world_3d.direct_space_state
    var ray_in:=PhysicsRayQueryParameters3D.create(Vector3(-4.,1.67,-.96),Vector3(-1.7,1.67,-.96),1)
    expect(space.intersect_ray(ray_in).is_empty(),"Transparent window hole not backed by invisible full wall")
    var window_border:=PhysicsRayQueryParameters3D.create(Vector3(-4.,1.08,-.96),Vector3(-1.7,1.08,-.96),1)
    expect(space.intersect_ray(window_border).get("collider")==north,"Solid sill remains collidable")
    var window_jamb:=PhysicsRayQueryParameters3D.create(Vector3(-4.,1.67,.25),Vector3(-1.7,1.67,.25),1)
    expect(space.intersect_ray(window_jamb).get("collider")==north,"Solid wall beside window stays collidable")
    var down:=PhysicsRayQueryParameters3D.create(Vector3(0.,3.,0.),Vector3(0.,-1.,0.),1)
    var ground:=space.intersect_ray(down)
    expect(ground.get("collider")==north and absf(ground.get("position",Vector3.DOWN).y)<.001,"Floor stands exactly at zero datum")
    var waterline:=Vector3(0.,1.,4.5)
    var inside:=Vector3(0.,1.,1.95)
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.30
    capsule.height=1.70
    expect(motion_fraction(space,capsule,north,waterline,inside)>.999,"Capsule enters through modeled open doorway")
    expect(motion_fraction(space,capsule,north,inside,waterline)>.999,"Capsule exits through same doorway")
    expect(motion_fraction(space,capsule,north,waterline+Vector3.RIGHT*2.,inside+Vector3.RIGHT*2.)<.98,"Capsule cannot enter through adjacent wall")
    expect(motion_fraction(space,capsule,west,waterline,inside)<.98,"Closed door stops actor under rotated and translated lot")
    expect(west.get_child_count()<=96,"Deterministic physics body budget")
    print("Structure collision suite: ",failures," failures, open=",north.get_child_count(),", closed=",west.get_child_count())
    quit(int(failures>0))
func motion_fraction(space:PhysicsDirectSpaceState3D,capsule:CapsuleShape3D,
        node:Node3D, from:Vector3, to:Vector3)->float:
    var query:=PhysicsShapeQueryParameters3D.new()
    query.shape=capsule
    query.transform=Transform3D(Basis.IDENTITY,node.to_global(from))
    query.motion=node.to_global(to)-query.transform.origin
    query.collision_mask=1
    query.margin=.001
    var fractions:=space.cast_motion(query)
    return fractions[0] if not fractions.is_empty() else 0.
