extends SceneTree
const VILLAGE := preload("res://src/tactical/generation/village_house.gd")
const SIG := preload("res://tests/mesh_triangle_signature.gd")
var failures := 0

func _initialize() -> void:
    call_deferred("run")

func expect(ok: bool, why: String) -> void:
    if not ok:
        failures += 1
        printerr(why)

func run() -> void:
    var maker := VILLAGE.new()
    for recipe in 9:
        var before := maker.make(2,false,true,recipe)
        var before_keys := SIG.triangle_keys(before.mesh)
        var parts := maker.make_paired_door_preview(recipe)
        if recipe in [2,5,6]:
            expect(not parts.is_empty(),"Paired original recipe can emit a detached assembly: %d" % recipe)
            if not parts.is_empty():
                check_parts(parts,before_keys)
                check_open_preview(parts)
                parts.shell.free()
            var front_only := maker.make_paired_door_preview(recipe,0.,true)
            expect(not front_only.is_empty() and front_only.parts.size()==3,
                "A stock-equivalent front-only split keeps the back in the shell")
            if not front_only.is_empty():
                var front_keys := SIG.triangle_keys(front_only.shell.mesh)
                for part: Dictionary in front_only.parts:
                    expect(part.face=="front","Front-only selection cannot unbake the rear door")
                    front_keys.append_array(SIG.triangle_keys(part.mesh))
                front_keys.sort()
                expect(front_keys==before_keys,"Front-only split preserves both closed authored faces")
                front_only.shell.free()
        else:
            expect(parts.is_empty(),"Unsupported door recipes do not emit preview parts")
        var after := maker.make(2,false,true,recipe)
        expect(before.mesh==after.mesh and before_keys==SIG.triangle_keys(after.mesh),
            "Assembly requests never replace or mutate the standard mesh cache")
        before.free()
        after.free()
    check_fitted_quick_leaf(maker)
    print("Procedural paired door source assembly failures=",failures)
    quit(int(failures>0))

func check_parts(assembly: Dictionary, before: PackedStringArray) -> void:
    var mesh: Mesh = assembly.shell.mesh
    var combined := SIG.triangle_keys(mesh)
    var ids := {}
    for part: Dictionary in assembly.parts:
        var key: String = part.face+":"+part.role
        expect(not ids.has(key),"Unique face/part key")
        ids[key] = true
        var geometry: Mesh = part.mesh
        expect(geometry!=null and geometry.get_surface_count()==1,"One mesh surface per separate part")
        if geometry:
            combined.append_array(SIG.triangle_keys(geometry))
            if part.role!="backing":
                var pivot: Vector3 = part.pivot
                expect(absf(absf(pivot.z)-3.827)<.0001 and absf(pivot.x)>.55,
                    "Leaf pivot remains at the outer side of its own aperture")
                var inward := Basis(Vector3.UP,PI*.5)
                var rotated := Transform3D(inward,pivot-inward*pivot)
                expect((rotated*pivot).is_equal_approx(pivot)
                    and SIG.triangle_keys(geometry,rotated)!=SIG.triangle_keys(geometry),
                    "Rotating a detached leaf leaves its hinge fixed")
    combined.sort()
    expect(combined==before,"Closed shell plus separate doors exactly reproduce original triangle signature")
    expect(ids.size()==6 and not assembly.shell.is_inside_tree() and assembly.shell.get_child_count()==0,
        "Two detached entries; no live changes")

func check_open_preview(assembly: Dictionary, only_front := false) -> void:
    # Opening-only visual proof. This does not verify fitted actor headroom,
    # hinges during transit, a collision profile, or an enabled game feature.
    var static_faces: PackedVector3Array = assembly.shell.mesh.get_faces()
    var moved: Array[PackedVector3Array] = []
    for part: Dictionary in assembly.parts:
        if part.role=="backing":
            continue
        var pivot: Vector3 = part.pivot
        var yaw := PI*.5 if part.role=="leaf_left" else -PI*.5
        var basis := Basis(Vector3.UP,yaw)
        var pose := Transform3D(basis,pivot-basis*pivot)
        var triangles: PackedVector3Array = part.mesh.get_faces()
        for i in triangles.size():
            triangles[i] = pose*triangles[i]
        moved.append(triangles)
    for side: int in ([1] if only_front else [-1,1]):
        for x: float in [-.38,0.,.38]:
            for y: float in [.72,1.4,2.05]:
                var start := Vector3(x,y,side*4.35)
                var finish := Vector3(x,y,side*3.05)
                expect(not part_hit(static_faces,start,finish),"Fixed jambs preserve the detached center opening")
                for triangles in moved:
                    expect(not part_hit(triangles,start,finish),"Parked-open leaf is clear of the center opening")
        expect(part_hit(static_faces,Vector3(1.3,1.4,side*4.35),Vector3(1.3,1.4,side*3.55)),
            "Adjacent wall stays exactly where it was")


func part_hit(faces: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
    for i in range(0,faces.size(),3):
        if Geometry3D.segment_intersects_triangle(from,to,faces[i],faces[i+1],faces[i+2])!=null:
            return true
    return false

func check_fitted_quick_leaf(maker) -> void:
    var untrimmed: Dictionary = maker.make_paired_door_preview(2,3.12,true)
    var trimmed: Dictionary = maker.make_paired_door_preview(2,3.12,true,false,.37)
    expect(not untrimmed.is_empty() and not trimmed.is_empty(),
        "Quick smallholding retains a separate floor-aligned front option")
    if untrimmed.is_empty() or trimmed.is_empty():
        return
    var height_scale := 6.589458/6.4
    var actual_parts := 0
    for i in trimmed.parts.size():
        var old_part: Dictionary = untrimmed.parts[i]
        var part: Dictionary = trimmed.parts[i]
        var old_box: AABB = old_part.mesh.get_aabb()
        var box: AABB = part.mesh.get_aabb()
        if part.role=="backing":
            expect(box.position.y>.37 and box.end.y<3.12-.091,"Closed seam backing clears the actual finish floor and lintel")
            continue
        actual_parts += 1
        expect(old_box.position.y<.37 and old_box.end.y>3.12-.091,
            "Untrimmed source intersects the surveyed floor and lintel")
        expect((box.position.y-.37)*height_scale>.0079 and (3.12-.091-box.end.y)*height_scale>.009,
            "Refit keeps a real measured clearance above the plinth and under the lintel")
        expect(is_equal_approx(box.position.x,old_box.position.x) and is_equal_approx(box.end.x,old_box.end.x)
            and is_equal_approx(box.position.z,old_box.position.z) and is_equal_approx(box.end.z,old_box.end.z)
            and is_equal_approx(part.pivot.x,old_part.pivot.x) and is_equal_approx(part.pivot.z,old_part.pivot.z),
            "Refit never widens leaf, moves its horizontal hinge, or changes floor-plan clearance")
    expect(actual_parts==2 and SIG.triangle_keys(trimmed.shell.mesh)==SIG.triangle_keys(untrimmed.shell.mesh),
        "Only the two leaves and independent backing change; fixed front trim and rear stay exact")
    check_open_preview(trimmed,true)
    expect(maker.make_paired_door_preview(2,3.12,false,false,.37).is_empty()
        and maker.make_paired_door_preview(2,3.12,true,false,1.8).is_empty(),
        "No refitting an unselected or implausible entrance")
    untrimmed.shell.free()
    trimmed.shell.free()
