extends SceneTree

const G := preload("res://src/tactical/generation/structure_glazing.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr(note)

func run() -> void:
    var owner := Node3D.new()
    var size := Vector3(6.169789,6.783001,7.068204)
    var datum := .02722299099
    var grade_c := {"id":"grade_c_left","face":"left","kind":"window",
        "rect":Rect2(-1.53,datum+1.205,1.14,1.02)}
    check(G.build(owner,size,[grade_c],true)==null,"Detached interior owner refused")
    root.add_child(owner)
    check(G.build(owner,size,[grade_c])==null,"Default-off owner produces no pane")
    check(G.build(null,size,[grade_c],true)==null,"Missing owner produces no pane")
    var door := {"id":"door","face":"front","kind":"door","rect":Rect2(-.775,0.,1.55,2.48)}
    check(G.build(owner,size,[door],true)==null,"Door-only building produces no pane")
    check(G.build(owner,size,[grade_c,grade_c],true)==null,"Duplicate opening ID fails closed")
    var overlap := grade_c.duplicate()
    overlap.id = "other"
    check(G.build(owner,size,[grade_c,overlap],true)==null,"Overlap fails closed")
    var wrong := grade_c.duplicate()
    wrong.rect = Rect2(NAN,datum,1.,1.)
    check(G.build(owner,size,[wrong],true)==null,"Malformed geometry fails closed")
    check(G.build(owner,size,[grade_c],true,.24,.25)==null,"Plane outside wall fails closed")
    var too_many := []
    for i in G.MAX_PANES+1:
        too_many.append({"id":str(i),"face":"rear","kind":"window","rect":Rect2(-3.+i*.46,1.,.22,.9)})
    check(G.build(owner,size,too_many,true)==null,"Bounded pane count")
    var one := G.build(owner,size,[grade_c],true)
    var arms := [grade_c,door,
        {"id":"right","face":"right","kind":"window","rect":Rect2(-.5,1.1,1.,1.)},
        {"id":"front","face":"front","kind":"window","rect":Rect2(1.3,1.1,1.,1.)},
        {"id":"rear","face":"back","kind":"window","rect":Rect2(-.5,1.1,1.,1.)}]
    var all := G.build(owner,size,arms,true)
    check(one!=null and all!=null,"Both certified houses build")
    if one and all:
        var local_aabb := one.get_aabb()
        check(is_equal_approx(local_aabb.position.x,-size.x*.5+.106)
            and is_equal_approx(local_aabb.size.z,1.128) and is_equal_approx(local_aabb.size.y,1.008)
            and is_equal_approx(local_aabb.position.y,datum+1.211),"Actual Grade C left-pane inset/depth/size")
        check(one.get_parent()==null and all.get_parent()==null,"Caller retains explicit attach and removal ownership")
        owner.add_child(one)
        owner.add_child(all)
        owner.rotation.y = 1.15120208
        owner.position = Vector3(14.,2.,-17.)
        var center := one.to_global(local_aabb.get_center())
        check(center.distance_to(owner.to_global(Vector3(-size.x*.5+.106,datum+1.715,-.96)))<.0001,
            "Pane stays in authored plane after owner rotation and grade offset")
        check(one.material_override==all.material_override and one.mesh.get_surface_count()==1
            and all.mesh.get_surface_count()==1,"One shared material; one surface per lot")
        check(all.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            and all.gi_mode==GeometryInstance3D.GI_MODE_DISABLED
            and all.find_children("*","CollisionObject3D",true,false).is_empty(),"Visual-only/no shadows/no GI")
        var arrays := all.mesh.surface_get_arrays(0)
        var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
        check(positions.size()==24 and normals.size()==24,"Four windows; exactly two triangles per window; no door panes")
        for i in [0,6,12,18]:
            var n := [Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD][i/6] as Vector3
            var plane := (size.x*.5 if i<12 else size.z*.5)-.106
            for j in range(i,i+6):
                check(normals[j].dot(n)>.9999 and is_equal_approx(positions[j].dot(n),plane),
                    "Correct face normal and inward offset on four orientations")
    else:
        if one: one.free()
        if all: all.free()
    owner.free()
    print("Structure glazing failures=",failures,"; four faces, two triangles/window, shared material, strict opt-in")
    quit(int(failures>0))
