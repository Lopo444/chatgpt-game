extends "res://tests/walkin_handoff_diagnostic.gd"

const SUPPORT := preload("res://tests/terrain_walkin_support.gd")
var terrain: StaticBody3D

func run() -> void:
    if "--terrain-walkin-preview" not in OS.get_cmdline_user_args():
        print("Terrain walk-in preview disabled; no generated field or input activated.")
        quit(0)
        return
    if "--walkin-handoff-campaign" in OS.get_cmdline_user_args():
        await campaign_case()
    else:
        await quick_case()
    print("Terrain walk-in preview failures: ",int(failed))
    quit(int(failed))

func exercise(field, source: Dictionary) -> void:
    await physics_frame
    var original: StaticBody3D
    for entry: Dictionary in field.obstacles:
        if entry.node.name==source.id:
            original = entry.node
            break
    var terrain_nodes: Array[Node] = field.find_children("HeightfieldTerrain","StaticBody3D",true,false)
    if not original or terrain_nodes.is_empty():
        check(false,"Generated lot or native collider unavailable")
        return
    terrain = terrain_nodes[0] as StaticBody3D
    var layer := original.collision_layer
    var terrain_layer := terrain.collision_layer
    var original_visible := original.visible
    var terrain_shapes := terrain.get_shape_owners()
    var invalid: Dictionary = source.data.duplicate()
    invalid.version = 0
    check(SUPPORT.prepare(original,terrain,source.data,false).is_empty()
        and SUPPORT.prepare(original,terrain,invalid,true).is_empty()
        and original.collision_layer==layer and original.visible==original_visible,
        "Default-off and invalid profile leave original geometry untouched")
    var obstruction := StaticBody3D.new()
    field.add_child(obstruction)
    obstruction.global_position = original.to_global(Vector3(source.data.door_x,.24,
        source.data.size.z*.5+SUPPORT.REACH))
    FIXTURE.box(obstruction,Vector3.ZERO,Vector3(.45,.35,.45),StandardMaterial3D.new())
    await physics_frame
    check(SUPPORT.prepare(original,terrain,source.data,true).is_empty()
        and original.collision_layer==layer and original.visible==original_visible,
        "Unexpected real collider at a surveyed edge rejects without touching original")
    obstruction.free()
    await physics_frame
    var prepared := SUPPORT.prepare(original,terrain,source.data,true)
    if prepared.is_empty():
        check(false,"Actual native survey rejected; stock collider retained")
        return
    for unit: TacticalUnit in field.units:
        if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            actor = unit
            break
    if not actor:
        (prepared.shell as StaticBody3D).free()
        check(false,"No deployed infantry")
        return
    var original_actor_pose := actor.global_transform
    var old_goal := actor.move_goal
    var old_velocity := actor.velocity
    var old_mode := actor.motion_mode
    var old_snap := actor.floor_snap_length
    var old_constant := actor.floor_constant_speed
    var body_shapes: Array[Node] = actor.find_children("*","CollisionShape3D",false,false)
    body_shape = body_shapes.front() as CollisionShape3D
    var capsule := body_shape.shape as CapsuleShape3D
    check(capsule!=null and is_equal_approx(capsule.radius,.55) and is_equal_approx(capsule.height,2.2)
        and is_equal_approx(body_shape.position.y,1.2),"Existing production capsule remains exact")
    # Co-located swap only after the original accepted structure, native grade,
    # and actual actor are all authenticated in this throwaway field.
    shell = prepared.shell
    field.add_child(shell)
    shell.global_transform = original.global_transform
    original.collision_layer = 0
    original.hide()
    far_edge = source.data.size.z*.5
    floor_origin_y = float(prepared.floor_top)-.10
    actor.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
    actor.floor_snap_length = .16
    actor.floor_constant_speed = true
    var start_z := far_edge+SUPPORT.REACH+.65
    actor.global_position = shell.to_global(Vector3(source.data.door_x,.35,start_z))
    await settle(actor)
    check(actor.is_on_floor() and support_body()==terrain,"Native terrain supports actual capsule beyond local apron")
    exterior_anchor = actor.global_position + Vector3.UP*.045
    var rts_pose: Transform3D = field.camera.global_transform
    field.hud.select_all(actor)
    toggle(field)
    field.orders.yaw = original.global_basis.get_euler().y
    verify_pose(field,"Outside native terrain")
    var ingress := await walk(field,Vector2(0.,-1.),far_edge-1.15)
    await settle(actor)
    check(ingress.crossings==1 and ingress.reached and ingress.saw_native and ingress.saw_fixture
        and actor.is_on_floor() and support_body()==shell
        and absf(shell.to_local(actor.global_position).y-floor_origin_y)<.02,
        "Terrain-to-apron-to-floor continuity under actual possessed capsule")
    var inside := actor.global_transform
    var id := actor.tactical_id
    field.orders.leave()
    check(actor.global_transform.is_equal_approx(inside) and actor.tactical_id==id
        and field.camera.global_transform.is_equal_approx(rts_pose),"Same actor and location on indoor RTS return")
    toggle(field)
    field.orders.yaw = original.global_basis.get_euler().y
    verify_pose(field,"Indoor reacquire")
    check(actor.global_transform.is_equal_approx(inside),"Reacquisition keeps actor and position")
    var egress := await walk(field,Vector2(0.,1.),start_z-.14)
    await settle(actor)
    check(egress.crossings==1 and egress.reached and egress.saw_native and egress.saw_fixture
        and actor.is_on_floor() and support_body()==terrain,"Floor-to-apron-to-native ground continuity")
    check(terrain.collision_layer==terrain_layer and terrain.get_shape_owners()==terrain_shapes
        and actor.get_collision_exceptions().is_empty() and prepared.native_join_error<.00001,
        "No native terrain shape or exception changes; outer sampled edges meet native elevation")
    field.orders.leave()
    var was_stopped := actor.global_transform
    preview_step(field,Vector2(0.,-1.))
    check(actor.global_transform.is_equal_approx(was_stopped),"Walking input is rejected outside preview possession")
    actor.global_transform = original_actor_pose
    actor.move_goal = old_goal
    actor.velocity = old_velocity
    actor.motion_mode = old_mode
    actor.floor_snap_length = old_snap
    actor.floor_constant_speed = old_constant
    original.collision_layer = layer
    original.visible = original_visible
    shell.free()
    check(original.collision_layer==layer and original.visible==original_visible and not is_instance_valid(shell),
        "Reverting disposes of replica and restores original solid building")
    print("Native terrain preview lot=",source.id," apron vertices=",prepared.survey_vertices,
        " native edge delta=",prepared.native_join_error," steps=",ingress.max_step,"/",egress.max_step,
        " vertical steps=",ingress.max_dy,"/",egress.max_dy," crosses=",ingress.crossings,"/",egress.crossings)

func preview_step(field, axis: Vector2) -> void:
    if field.orders.actor!=actor or not actor.possessed or not is_instance_valid(shell):
        return
    var dt := 1.0 / Engine.physics_ticks_per_second
    var planar := Vector3(axis.x,0.,axis.y).limit_length().rotated(Vector3.UP,field.orders.yaw)*2.65
    actor.velocity = Vector3(planar.x,maxf(-1.5,actor.velocity.y-9.8*dt),planar.z)
    actor.move_and_slide()
    field.orders.camera_step(0.0)

func support_body() -> Object:
    var feet := actor.global_position+Vector3.UP*.1
    var ray := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.20,feet-Vector3.UP*.25,1,[actor.get_rid()])
    var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
    return hit.get("collider")

func walk(field, axis: Vector2, target_z: float) -> Dictionary:
    var result := {"crossings":0,"reached":false,"saw_native":false,"saw_fixture":false,
        "max_step":0.,"max_dy":0.}
    for i in 230:
        await physics_frame
        var before := actor.global_position
        var prior := shell.to_local(before)
        preview_step(field,axis)
        var after := shell.to_local(actor.global_position)
        result.max_step = maxf(result.max_step,before.distance_to(actor.global_position))
        result.max_dy = maxf(result.max_dy,absf(prior.y-after.y))
        # A floor hit from the moving production capsule authenticates contact;
        # floor height alone or a ray through a floating feet pose does not.
        if actor.is_on_floor():
            for j in actor.get_slide_collision_count():
                var hit := actor.get_slide_collision(j)
                if hit.get_normal().y>.8:
                    result.saw_native = result.saw_native or hit.get_collider()==terrain
                    result.saw_fixture = result.saw_fixture or hit.get_collider()==shell
        if (prior.z>=far_edge)!=(after.z>=far_edge):
            result.crossings += 1
            check(absf(after.x)<.10,"Continuous center crossing of rotated aperture")
        if (axis.y<0. and after.z<=target_z) or (axis.y>0. and after.z>=target_z):
            result.reached = true
            break
    check(result.max_step<.09 and result.max_dy<.045,
        "No per-tick seam displacement or vertical discontinuity")
    return result
