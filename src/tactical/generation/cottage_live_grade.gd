extends RefCounted
## Bounded Grade C footing against the actual native terrain collision.
## No exception or heightfield mutation; the outer apron edge is sewn to native heights.

const PROFILE := preload("res://src/tactical/generation/structure_collision_profile.gd")
const FURNITURE := preload("res://src/tactical/generation/grade_c_furniture_profile.gd")
const HALF_WIDTH := 1.25
const REACH := 3.25
const ROWS := 13
const COLS := 10
const LIMIT := .20

static func entry_rect(center: float) -> Rect2:
    return Rect2(center-.775,0.,1.55,2.48)

static func prepare(original: StaticBody3D, terrain: StaticBody3D, data: Dictionary, enabled: bool, furniture_digest := "") -> Dictionary:
    if not enabled or not is_instance_valid(original) or not is_instance_valid(terrain)         or not original.is_inside_tree() or original.collision_layer!=1         or not data.get("size") is Vector3 or not data.get("door_x") is float:
        return {}
    var openings := [{"id":"grade_c_front","kind":"door","face":"front","rect":entry_rect(data.door_x)}]
    # The reviewed side aperture stays glass-solid; do not compile it as a passage.
    var plan := PROFILE.compile(data.size,.24,openings)
    var shell := PROFILE.build(plan,1,0,false)
    if not shell:
        return {}
    var half: Vector3 = data.size*.5
    var ground := original.get_world_3d().direct_space_state
    var floor_top := -INF
    # The generated terrain still exists beneath the floor, so it must be
    # entirely below the new slab in the room footprint.
    for j in 17:
        for i in 17:
            var p := Vector3(lerpf(-half.x,half.x,i/16.0),0.,lerpf(-half.z,half.z,j/16.0))
            var native := native_y(original,terrain,ground,p)
            if not is_finite(native):
                shell.free()
                return {}
            floor_top = maxf(floor_top,native+.035)
    if not is_finite(floor_top) or absf(floor_top)>LIMIT:
        shell.free()
        return {}
    if furniture_digest!="":
        var props := FURNITURE.descriptors(data.size,furniture_digest,floor_top)
        if not props.is_empty():
            var with_props := PROFILE.build(PROFILE.compile(data.size,.24,openings,.24,0.,props),1,0,false)
            if with_props:
                shell.free()
                shell = with_props
                shell.set_meta("grade_c_furniture_collision",true)
    var points := PackedVector3Array()
    var max_join_error := 0.0
    for j in ROWS+1:
        for i in COLS+1:
            var t := float(j)/ROWS
            var u := float(i)/COLS*2.-1.
            var p := Vector3(data.door_x+u*HALF_WIDTH,0.,half.z+j*(REACH+.06)/ROWS-.06)
            var native := native_y(original,terrain,ground,p)
            if not is_finite(native):
                shell.free()
                return {}
            # Cemented threshold blending into the land, including side
            # edges. Beyond the center span the threshold lies behind jambs.
            var lateral := 1.-smoothstep(.66,1.,absf(u))
            var weight := lateral*(1.-smoothstep(0.,1.,t))
            p.y = lerpf(native,maxf(floor_top,native),weight)
            if j==ROWS or i==0 or i==COLS:
                max_join_error = maxf(max_join_error,absf(native-p.y))
            if j>0 and absf(points[(j-1)*(COLS+1)+i].y-p.y)>.30*(REACH+.06)/ROWS:
                shell.free()
                return {}
            points.append(p)
    var faces := PackedVector3Array()
    for j in ROWS:
        for i in COLS:
            var a := j*(COLS+1)+i
            var c := a+COLS+1
            faces.append_array(PackedVector3Array([points[a],points[a+1],points[c],
                points[a+1],points[c+1],points[c]]))
    var collision := CollisionShape3D.new()
    var shape := ConcavePolygonShape3D.new()
    shape.backface_collision = true
    shape.set_faces(faces)
    collision.shape = shape
    collision.name = "TerrainJoinedApron"
    shell.add_child(collision)
    for child: CollisionShape3D in shell.get_children():
        if child.get_meta("role","") in ["floor","prop"]:
            child.position.y += floor_top
    return {"shell":shell,"floor_top":floor_top,"native_join_error":max_join_error,
        "survey_vertices":points.size()}

static func native_y(lot: StaticBody3D, terrain: StaticBody3D,
        ground: PhysicsDirectSpaceState3D, local: Vector3) -> float:
    var target := lot.to_global(local)
    var q := PhysicsRayQueryParameters3D.create(target+Vector3.UP*.55,
        target-Vector3.UP*.55,1,[lot.get_rid()])
    var hit := ground.intersect_ray(q)
    if hit.is_empty() or hit.collider!=terrain:
        return NAN
    return lot.to_local(hit.position).y
