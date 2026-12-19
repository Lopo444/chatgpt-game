extends "res://tests/walkin_handoff_diagnostic.gd"
## Read-only survey of one real generated lot. No colliders, saves, or art change.

const CATALOG := preload("res://src/tactical/generation/rural_facade_catalog.gd")
const FIT := preload("res://src/tactical/generation/structure_access_clearance.gd")
const LOT_NAME := "GeneratedBuilding_69"
const SEED := 1735689600

func run() -> void:
    OS.set_environment("FIELD_PORTABLE","1")
    await campaign_case()
    print("Second-lot structure survey failures: ",int(failed))
    quit(int(failed))

func exercise(field, _first_lot: Dictionary) -> void:
    var stock: StaticBody3D
    var visual: MeshInstance3D
    for item: Dictionary in field.obstacles:
        var body := item.get("node") as StaticBody3D
        if not body or body.name!=LOT_NAME:
            continue
        stock = body
        for child in stock.get_children():
            if child is MeshInstance3D and child.get_meta("rural_facade_id","")==CATALOG.identifier(6):
                visual = child
                break
        break
    check(stock!=null and visual!=null and field.map_seed==SEED,
        "Second distinct generated California lot uses the expected estate facade")
    if not stock or not visual:
        return
    var faces := visual.mesh.get_faces()
    check(not faces.is_empty(),"The in-world visible mesh provides actual triangles")
    var opening := CATALOG.aperture(CATALOG.DOOR_PAIRED,true)
    var openings_blocked := 0
    var controls_blocked := 0
    var count := 0
    # Horizontal samples above the plinth, inside the authored aperture. A
    # shared front wall part must not be silently interpreted as a movable leaf.
    for face: int in [-1,1]:
        for ix in 7:
            for iy in 7:
                var x := lerpf(opening.position.x+.09,opening.end.x-.09,ix/6.)
                var y := lerpf(maxf(opening.position.y+.22,.65),opening.end.y-.12,iy/6.)
                var p := Vector3(x,y,face*4.5)
                var q := Vector3(x,y,face*3.55)
                if mesh_hit(faces,p,q):
                    openings_blocked += 1
                var control_x := 1.25+x*.09
                if mesh_hit(faces,Vector3(control_x,y,face*4.5),Vector3(control_x,y,face*3.55)):
                    controls_blocked += 1
                count += 1
    var floor_hits := 0
    for ix: float in [-1.,0.,1.]:
        for iz: float in [-1.,0.,1.]:
            if mesh_hit(faces,Vector3(ix,1.4,iz),Vector3(ix,-.9,iz)):
                floor_hits += 1
    var collider := stock.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
    var shape := collider.shape as BoxShape3D
    var door_width := opening.size.x*absf(visual.scale.x)
    var floor_height := visual.position.y+.37*visual.scale.y
    var grade_low := INF
    var grade_high := -INF
    var z_face := 4.*absf(visual.scale.z)
    for face: int in [-1,1]:
        for x: float in [-.45,0.,.45]:
            for z: float in [.05,.40,.85,1.20]:
                var world := stock.to_global(Vector3(x,0.,face*(z_face+z)))
                var ground: float = field.terrain_height_at(world)-stock.global_position.y
                grade_low = minf(grade_low,ground)
                grade_high = maxf(grade_high,ground)
    print("SECOND_LOT id=%s recipe=%s pose=%s size=%s art_scale=%s authored_door_m=%.3f" %
        [stock.name,visual.get_meta("rural_facade_id"),stock.global_transform,shape.size,visual.scale,door_width])
    print("SECOND_LOT screen=%d/%d adjacent_wall=%d/%d base_hits=%d/9 plinth_m=%.3f grade=[%.3f, %.3f] child_meshes=%d" %
        [openings_blocked,count,controls_blocked,count,floor_hits,floor_height,grade_low,grade_high,
        stock.find_children("*","MeshInstance3D",false,false).size()])
    check(controls_blocked==count and floor_hits==9,"Stock wall and base controls agree")
    check(openings_blocked==count and visual.get_child_count()==0 and stock.collision_layer==1,
        "The paired door is baked into the visible shell, not a separately openable assembled part")
    var actor_capsule: CapsuleShape3D
    var actor_body_offset := 0.0
    for unit: TacticalUnit in field.units:
        if unit.kind!="infantry" or not unit.deployed():
            continue
        for child in unit.get_children():
            if child is CollisionShape3D and child.shape is CapsuleShape3D:
                actor_capsule = child.shape
                actor_body_offset = child.position.y
                break
        if actor_capsule:
            break
    check(actor_capsule!=null,"Check the building against the real standing infantry collider")
    if not actor_capsule:
        return
    var lintel_clearance := INF
    for face: int in [-1,1]:
        # End the segment outside the closed slab's envelope. This measures
        # the retained trim and wall, not the door that could later be removed.
        var profile_clearance := 0.0
        var previously_open := false
        for i in range(1,276):
            var local_h := .01*i
            var mesh_y := (floor_height+local_h-visual.position.y)/visual.scale.y
            var blocked := mesh_hit(faces,Vector3(0.,mesh_y,face*4.24),Vector3(0.,mesh_y,face*3.94))
            if not blocked:
                previously_open = true
                profile_clearance = local_h
            elif previously_open:
                break
        lintel_clearance = minf(lintel_clearance,profile_clearance)
    var standing_top := actor_body_offset+actor_capsule.height*.5
    check(lintel_clearance>1.7 and lintel_clearance<standing_top,
        "Even after excluding the baked door, the fixed header clips the real standing collider")
    check(not FIT.fits_standing(Rect2(-door_width*.5,0.,door_width,lintel_clearance),
        actor_capsule,Vector3.UP*actor_body_offset),"Reusable clearance guard rejects the actual undersized estate")
    check(FIT.fits_standing(Rect2(-.775,0.,1.55,2.48),actor_capsule,Vector3.UP*actor_body_offset),
        "Same standing actor passes the existing Grade C profile")
    check(not FIT.fits_standing(Rect2(-.55,0.,1.10,2.48),actor_capsule,Vector3.UP*actor_body_offset)
        and not FIT.fits_standing(Rect2(-.775,.24,1.55,2.48),actor_capsule,Vector3.UP*actor_body_offset)
        and not FIT.fits_standing(Rect2(-.775,0.,1.55,INF),actor_capsule,Vector3.UP*actor_body_offset),
        "Narrow jamb, unsupported raised sill and nonfinite value fail closed")
    print("SECOND_LOT measured_center_clearance_m=%.2f standing_capsule_top_m=%.2f; keep closed" %
        [lintel_clearance,standing_top])
    check(field.live_cottage==null,"Survey does not activate stock colliders or the other cottage")

func mesh_hit(faces: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
    for i in range(0,faces.size(),3):
        if Geometry3D.segment_intersects_triangle(from,to,faces[i],faces[i+1],faces[i+2])!=null:
            return true
    return false
