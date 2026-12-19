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
    check_stacked_windows()
    check_multi_face_budget()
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

func check_stacked_windows() -> void:
    var size := Vector3(12.,10.,8.)
    var cuts: Array[Dictionary] = []
    for i in 4:
        cuts.append({"id":"stack_%d"%i,"face":"front","kind":"window",
            "rect":Rect2(-1.,1.+2.*i,2.,1.)})
    var plan := PROFILE.compile(size,.24,cuts)
    expect(not plan.is_empty(),"Stacked apertures compile")
    if plan.is_empty():
        return
    cuts.reverse()
    expect(plan==PROFILE.compile(size,.24,cuts),"Compact partition is independent of source order")
    var front: Array[Dictionary] = []
    for box: Dictionary in plan.boxes:
        if box.id.begins_with("wall:front:"):
            front.append(box)
    expect(front.size()==7,"Four stacked apertures use seven wall boxes instead of thirteen")
    expect(plan.boxes.size()==11,"Remaining walls and floor keep the same shape budget")
    check_coverage(front,cuts)
    # A different arrangement needs horizontal spans; do not always transpose.
    for i in cuts.size():
        cuts[i].rect=Rect2(-4.+2.2*i,3.,1.2,1.)
    var side_by_side := PROFILE.compile(size,.24,cuts)
    expect(not side_by_side.is_empty(),"Row of four apertures compiles")
    if side_by_side.is_empty():
        return
    front.clear()
    for box: Dictionary in side_by_side.boxes:
        if box.id.begins_with("wall:front:"):
            front.append(box)
    expect(front.size()==7 and side_by_side.boxes.size()==11,
        "Side-by-side apertures retain the cheaper horizontal partition")
    check_coverage(front,cuts)

func check_coverage(panels: Array[Dictionary], cuts: Array[Dictionary]) -> void:
    var x_edges: Array[float] = [-6.,6.]
    var y_edges: Array[float] = [0.,10.]
    var panel_rects: Array[Rect2] = []
    for box: Dictionary in panels:
        var center: Vector3 = box.center
        var dims: Vector3 = box.size
        var panel := Rect2(Vector2(center.x-dims.x*.5,center.y-dims.y*.5),Vector2(dims.x,dims.y))
        panel_rects.append(panel)
        x_edges.append_array([panel.position.x,panel.end.x])
        y_edges.append_array([panel.position.y,panel.end.y])
    for aperture: Dictionary in cuts:
        var rect: Rect2 = aperture.rect
        x_edges.append_array([rect.position.x,rect.end.x])
        y_edges.append_array([rect.position.y,rect.end.y])
    x_edges.sort()
    y_edges.sort()
    for ix in x_edges.size()-1:
        if x_edges[ix+1]-x_edges[ix]<.00001:
            continue
        for iy in y_edges.size()-1:
            if y_edges[iy+1]-y_edges[iy]<.00001:
                continue
            var p := Vector2((x_edges[ix]+x_edges[ix+1])*.5,(y_edges[iy]+y_edges[iy+1])*.5)
            var solid := Rect2(-6.,0.,12.,10.).has_point(p)
            for aperture: Dictionary in cuts:
                var rect: Rect2 = aperture.rect
                if rect.has_point(p):
                    solid = false
            var count := 0
            for panel: Rect2 in panel_rects:
                if panel.has_point(p):
                    count += 1
            expect(count==int(solid),"One box per solid wall cell, zero per opening: "+str(p))

func check_multi_face_budget() -> void:
    var apertures: Array[Dictionary] = []
    for face: String in ["front","back","left","right"]:
        for i in 8:
            apertures.append({"id":"%s_%d"%[face,i],"face":face,"kind":"window",
                "rect":Rect2(-.75,.5+i,1.5,.45)})
    var plan := PROFILE.compile(Vector3(16.,9.,12.),.24,apertures)
    expect(not plan.is_empty(),"32 aligned apertures stay under the hard shape limit")
    if not plan.is_empty():
        expect(plan.boxes.size()==45,"32 apertures require 45 boxes, not the former 101")
    var too_many := apertures.duplicate()
    too_many.append({"id":"ninth_front","face":"front","kind":"window","rect":Rect2(3.,3.,1.,.5)})
    expect(PROFILE.compile(Vector3(16.,9.,12.),.24,too_many).is_empty(),
        "Global and per-face opening safeguards are unchanged")
