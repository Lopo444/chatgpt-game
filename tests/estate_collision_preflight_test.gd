extends "res://tests/walkin_handoff_diagnostic.gd"
## Read-only survey of one real generated lot. No colliders, saves, or art change.

const CATALOG := preload("res://src/tactical/generation/rural_facade_catalog.gd")
const FIT := preload("res://src/tactical/generation/structure_access_clearance.gd")
const VILLAGE := preload("res://src/tactical/generation/village_house.gd")
const APPROACH := preload("res://src/tactical/generation/structure_approach_survey.gd")
const LEAF := preload("res://src/tactical/generation/structure_hinged_leaf.gd")
const SHELL := preload("res://src/tactical/generation/structure_collision_profile.gd")
const BACKING := preload("res://src/tactical/generation/structure_paired_backing.gd")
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
    var lintel_clearance := center_headroom(faces,floor_height,visual.position.y,visual.scale.y)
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
    var maker := VILLAGE.new()
    check(maker.make_paired_door_preview(6,NAN).is_empty()
        and maker.make_paired_door_preview(6,3.55).is_empty()
        and maker.make_paired_door_preview(6,1.8).is_empty(),
        "The variant rejects invalid, out-of-wall, and undersized headers")
    var taller := maker.make_paired_door_preview(6,3.12)
    check(not taller.is_empty(),"A separate taller header can be generated without enabling this lot")
    var mouth := Rect2()
    if not taller.is_empty():
        var new_faces: PackedVector3Array = taller.shell.mesh.get_faces()
        var headroom := center_headroom(new_faces,floor_height,visual.position.y,visual.scale.y)
        var width := center_width(new_faces,visual.scale.x)
        var fitting := Rect2(-width*.5,0.,width,headroom)
        mouth = fitting
        check(FIT.fits_standing(fitting,actor_capsule,Vector3.UP*actor_body_offset),
            "Measured taller and wider retained aperture accepts the actual player envelope")
        check(headroom>2.39 and headroom<2.53 and width>1.18 and width<door_width,
            "Physical trim, scaling and roof limits remain represented")
        check(stock.get_child(0)!=taller.shell and not taller.shell.is_inside_tree()
            and visual.mesh.get_faces()==faces,
            "The detached version never replaces or alters the generated stock shell")
        print("SECOND_LOT detached_variant width_m=%.2f headroom_m=%.2f; height guard passes, not enabled" %
            [width,headroom])
        taller.shell.free()
    var sample := func(point: Vector3) -> float:
        return field.terrain_height_at(stock.to_global(point))-stock.global_position.y
    var tested := 0
    var front_plan: Dictionary = {}
    for face: int in [-1,1]:
        var accepted_plan: Dictionary = {}
        for length: float in [1.30,1.55,1.80,2.05,2.30,2.55,2.80,3.05,3.30]:
            var ramp := APPROACH.plan(face*(z_face+.11),face,floor_height,1.40,length,sample)
            if not ramp.is_empty():
                accepted_plan = ramp
                break
        if not accepted_plan.is_empty():
            tested += 1
            if face==1:
                front_plan = accepted_plan
            print("SECOND_LOT detached_yard_approach face=%d length=%.2fm slope=%.1f%% toe_join=%.3fm intrusion=%.3fm" %
                [face,accepted_plan.length,100.*accepted_plan.slope,accepted_plan.tie_in,accepted_plan.intrusion])
        else:
            print("SECOND_LOT no straight approach satisfies budget for face=",face)
    check(tested>0,"At least one side can support a simple surveyed apron; physics remains unverified")
    var unlevel := func(point: Vector3) -> float: return point.x*.1
    var obstruction := func(point: Vector3) -> float: return .6 if absf(point.z-1.)<.16 else 0.
    check(APPROACH.plan(0.,1,.35,1.4,2.,unlevel).is_empty(),"Cross-sloping toe is not a valid straight join")
    check(APPROACH.plan(0.,1,.35,1.4,2.,obstruction).is_empty(),"Buried ramp is refused")
    check(APPROACH.plan(0.,1,.35,1.4,.70,func(_p: Vector3) -> float: return 0.).is_empty(),
        "Floor needing a steep ramp is refused")
    if not front_plan.is_empty():
        await verify_approach(stock,front_plan,actor_capsule,actor_body_offset,mouth,shape.size)
    check(field.live_cottage==null,"Survey does not activate stock colliders or the other cottage")

func verify_approach(stock: StaticBody3D, q: Dictionary, made_capsule: CapsuleShape3D,
        offset_y: float, mouth: Rect2, shell_size: Vector3) -> void:
    const REVIEW_LAYER := 1<<20
    var apron := APPROACH.build_detached(q,REVIEW_LAYER)
    check(apron!=null and apron.get_child_count()==1,"The test approach instantiates one convex shape")
    if not apron:
        return
    stock.add_sibling(apron)
    apron.global_transform = stock.global_transform
    var deck := StaticBody3D.new()
    deck.collision_layer = REVIEW_LAYER
    deck.collision_mask = 0
    apron.add_child(deck)
    var deck_shape := CollisionShape3D.new()
    var slab := BoxShape3D.new()
    slab.size = Vector3(2.3,.20,2.8)
    deck_shape.shape = slab
    var direction := signf(q.toe_z-q.threshold_z)
    deck_shape.position = Vector3(0.,q.floor_y-.10,q.threshold_z-direction*1.4)
    deck.add_child(deck_shape)

    var plan := SHELL.compile(shell_size,.20,[
        {"id":"estate_front","face":"front","kind":"door","rect":mouth}
    ])
    var walls := SHELL.build(plan,REVIEW_LAYER,0,false)
    var assembly := add_estate_review_leaves(apron,stock,REVIEW_LAYER)
    var doors: Array[StaticBody3D] = []
    doors.assign(assembly.get("leaves",[]))
    var seam := assembly.get("backing") as StaticBody3D
    check(walls!=null and doors.size()==2 and seam!=null,"Detached house, approach and two fitted leaves share the exact field pose")
    if not walls or doors.size()!=2 or not seam:
        if walls:
            walls.free()
        apron.free()
        return
    apron.add_child(walls)
    walls.position.y = q.floor_y
    # Disposable capsule, native terrain and exact generated coordinates.
    # Only the diagnostic actor ignores the obstruction; production actors,
    # geometry, ambience and saves are untouched.
    var walker := CharacterBody3D.new()
    walker.collision_layer = 2
    walker.collision_mask = 1|REVIEW_LAYER
    walker.floor_snap_length = .22
    walker.floor_constant_speed = true
    var cc := CollisionShape3D.new()
    cc.shape = made_capsule
    cc.position.y = offset_y
    walker.add_child(cc)
    apron.add_child(walker)
    walker.add_collision_exception_with(stock)
    walker.position = Vector3(0.,q.toe_y+.28,q.toe_z+direction*.72)
    var forward := stock.global_basis.z*direction
    await physics_frame
    await physics_frame
    var origin := seam.position
    seam.position.x += .15
    check(BACKING.try_toggle(doors[0],doors[1],seam)==LEAF.Toggle.INVALID
        and doors[0].is_open and doors[1].is_open and not seam.visible,
        "Moved seam data fails closed without changing either leaf")
    seam.position = origin
    check(BACKING.try_toggle(doors[0],doors[1],seam)==LEAF.Toggle.CLOSED,"Real estate paired leaves close with no occupant in their sweep")
    await physics_frame
    var center := Vector3(0.,q.floor_y+1.4,q.threshold_z)
    var world := apron.get_world_3d().direct_space_state
    var center_probe := PhysicsRayQueryParameters3D.create(
        apron.to_global(center+Vector3.BACK*.4),apron.to_global(center+Vector3.FORWARD*.8),REVIEW_LAYER)
    check(world.intersect_ray(center_probe).get("collider")==seam and seam.visible,
        "The visible dark backing blocks the exact center seam of the closed pair")
    var held := false
    for i in 105:
        await physics_frame
        walker.velocity = forward*(-2.6 if i>=20 else 0.) + Vector3.UP*(walker.velocity.y-9.8/60.)
        walker.move_and_slide()
        for j in walker.get_slide_collision_count():
            if walker.get_slide_collision(j).get_collider() in doors:
                held = true
        if held:
            break
    check(held and (walker.position.z-q.threshold_z)*direction>0.,
        "Closed leaves physically stop the disposable infantry collider outside")
    walker.position = Vector3(0.,q.toe_y+.28,q.toe_z+direction*.72)
    walker.velocity = Vector3.ZERO
    await physics_frame
    await physics_frame
    check(BACKING.try_toggle(doors[0],doors[1],seam)==LEAF.Toggle.OPENED,"Reopening clears both estate leaves together")
    await physics_frame
    check(world.intersect_ray(center_probe).is_empty() and not seam.visible and seam.collision_layer==0,
        "Opening the pair clears both the visible backing and its center collision")
    var above := Vector3(0.,q.floor_y+mouth.end.y+.005,q.threshold_z)
    var above_probe := PhysicsRayQueryParameters3D.create(
        apron.to_global(above+Vector3.BACK*.4),apron.to_global(above+Vector3.FORWARD*.8),REVIEW_LAYER)
    check(world.intersect_ray(above_probe).get("collider")==walls,
        "The fitted opening clears its center but not the wall just above it")
    var saw_apron := false
    var saw_floor := false
    var largest_step := 0.
    for i in 150:
        await physics_frame
        var prior := walker.position.y
        var speed := 0. if i<20 else -2.6
        walker.velocity = forward*speed + Vector3.UP*(walker.velocity.y-9.8/60.)
        walker.move_and_slide()
        if i>=20:
            largest_step = maxf(largest_step,absf(walker.position.y-prior))
        for j in walker.get_slide_collision_count():
            var collision := walker.get_slide_collision(j)
            saw_apron = saw_apron or (collision.get_collider()==apron and collision.get_normal().y>.8)
            saw_floor = saw_floor or (collision.get_collider()==deck and collision.get_normal().y>.9)
        if (q.threshold_z-walker.position.z)*direction>.65 and saw_floor:
            break
    var reached: bool = (q.threshold_z-walker.position.z)*direction>.65
    check(reached and saw_apron and saw_floor and largest_step<.10,
        "Production-sized capsule moves from native grade onto the ramp and the isolated raised deck")
    print("SECOND_LOT combined approach/door movement: closed_stop=",held," open_reached=",reached,
        " apron=",saw_apron," floor=",saw_floor," max_step=",largest_step)
    var departed := false
    for i in 150:
        await physics_frame
        walker.velocity = forward*2.6 + Vector3.UP*(walker.velocity.y-9.8/60.)
        walker.move_and_slide()
        var local_from_toe: float = (walker.position.z-q.toe_z)*direction
        if local_from_toe>.45 and walker.is_on_floor():
            departed = true
            break
    check(departed,"Ordinary reverse walk exits the open estate back to native ground")
    print("SECOND_LOT combined return to native grade: ",departed)
    apron.free()


func add_estate_review_leaves(parent: Node3D, stock: StaticBody3D, layer: int) -> Dictionary:
    var out: Array[StaticBody3D] = []
    var backing: StaticBody3D
    var art: MeshInstance3D
    for child in stock.get_children():
        if child is MeshInstance3D and child.has_meta("rural_facade_id"):
            art = child
            break
    if not art:
        return {}
    var bundle := VILLAGE.new().make_paired_door_preview(6,3.12)
    if bundle.is_empty():
        return {}
    for part: Dictionary in bundle.parts:
        if part.face!="front":
            continue
        var body_mesh := ArrayMesh.new()
        var arrays: Array = part.mesh.surface_get_arrays(0)
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
        for i in vertices.size():
            vertices[i]=(vertices[i]-part.pivot)*art.scale
        for i in normals.size():
            normals[i]=(normals[i]/art.scale).normalized()
        arrays[Mesh.ARRAY_VERTEX]=vertices
        arrays[Mesh.ARRAY_NORMAL]=normals
        body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        if part.role=="backing":
            backing = BACKING.build(body_mesh,art.position+part.pivot*art.scale,layer)
            if backing:
                parent.add_child(backing)
            continue
        var open_yaw := PI*.5 if part.role=="leaf_left" else -PI*.5
        var leaf := LEAF.build(body_mesh,art.position+part.pivot*art.scale,open_yaw,0.,layer)
        if leaf:
            parent.add_child(leaf)
            out.append(leaf)
    bundle.shell.free()
    return {"leaves":out,"backing":backing}


func center_headroom(faces: PackedVector3Array, floor_height: float,
        mesh_origin_y: float, mesh_scale_y: float) -> float:
    var lintel_clearance := INF
    for face: int in [-1,1]:
        # End the segment outside the closed slab's envelope. This measures
        # the retained trim and wall, not the door that could later be removed.
        var profile_clearance := 0.0
        var previously_open := false
        for i in range(1,276):
            var local_h := .01*i
            var mesh_y := (floor_height+local_h-mesh_origin_y)/mesh_scale_y
            var blocked := mesh_hit(faces,Vector3(0.,mesh_y,face*4.24),Vector3(0.,mesh_y,face*3.94))
            if not blocked:
                previously_open = true
                profile_clearance = local_h
            elif previously_open:
                break
        lintel_clearance = minf(lintel_clearance,profile_clearance)
    return lintel_clearance


func center_width(faces: PackedVector3Array, mesh_scale_x: float) -> float:
    # Find independent left/right limits; retain the narrower symmetric span.
    var shortest := INF
    for face: float in [-1.,1.]:
        for side: float in [-1.,1.]:
            var half_width := 0.
            for i in range(1,100):
                var x := i*.01
                if mesh_hit(faces,Vector3(side*x,1.40,face*4.24),Vector3(side*x,1.40,face*3.94)):
                    break
                half_width = x
            shortest = minf(shortest,half_width)
    return shortest*2.*mesh_scale_x


func mesh_hit(faces: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
    for i in range(0,faces.size(),3):
        if Geometry3D.segment_intersects_triangle(from,to,faces[i],faces[i+1],faces[i+2])!=null:
            return true
    return false
