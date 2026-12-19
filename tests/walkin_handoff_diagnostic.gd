extends "res://tests/cottage_walkin_fixture_test.gd"
## Opt-in only. The diagnostic owns its motion loop, not ordinary TacticalUnit.tick.

class NeutralView extends Node3D:
    func update_pose(_actor, _dt: float) -> void:
        pass

var actor: TacticalUnit
var shell: StaticBody3D
var body_shape: CollisionShape3D
var far_edge := 0.0
var start := Vector3.ZERO
var exterior_anchor := Vector3.ZERO
var ignored_terrain: Array[RID] = []
var floor_origin_y := 0.0

func run() -> void:
    if "--walkin-handoff-diagnostic" not in OS.get_cmdline_user_args():
        print("Walk-in handoff disabled; no field or capsule created.")
        quit(0)
        return
    if "--walkin-handoff-campaign" in OS.get_cmdline_user_args():
        await campaign_case()
    else:
        await quick_case()
    print("Walk-in handoff failures: ",int(failed))
    quit(int(failed))

func quick_case() -> void:
    var field = FIELD.instantiate()
    field.map_size = "local"
    field.map_seed = 442217
    field.strategic_region_metadata = ""
    root.add_child(field)
    field.set_physics_process(false)
    field.set_process(false)
    var source := accepted(field)
    if source.is_empty():
        check(false,"No accepted seed cottage")
        field.free()
        return
    await exercise(field,source)
    field.free()

func campaign_case() -> void:
    var main := MAIN.instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system = SaveSystem.new("user://walkin_handoff_diagnostic_campaign")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    check(game.order_formation(FORMATION,SITE),"California campaign route accepted")
    check(game.negotiate("gbr","war"),"California campaign fixture engagement created")
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),
        game.game_state.simulation_unix_time)
    if not game.intercept(FORMATION):
        check(false,"Campaign field unavailable")
    else:
        var field = game.battle_host.field
        field.set_physics_process(false)
        field.set_process(false)
        var source := accepted(field)
        if source.is_empty():
            check(false,"No eligible California Campaign cottage")
        else:
            check(String(source.id)=="GeneratedBuilding_70" and field.map_seed==1735689600
                and source.data.size.distance_to(Vector3(6.169789,6.783001,7.068204))<.001
                and absf(source.basis.get_euler().y-1.15120208)<.001 and source.survey.size()==99,
                "Exact pinned Campaign seed, accepted lot, transform, and terrain survey")
            print("California Campaign seed=",field.map_seed," lot=",source.id," size=",source.data.size,
                " yaw=",source.basis.get_euler().y," surveyed points=",source.survey.size())
            await exercise(field,source)
    main.free()

func exercise(field, source: Dictionary) -> void:
    var original: StaticBody3D
    for entry: Dictionary in field.obstacles:
        if entry.node.name==source.id:
            original = entry.node
            break
    if not original:
        check(false,"Accepted source disappeared")
        return
    shell = FIXTURE.make(source.data)
    if not shell:
        check(false,"Segmented shell unavailable")
        return
    var production_pose := original.global_transform
    field.add_child(shell)
    shell.global_transform = production_pose
    if not FIXTURE.fit_grade(shell,source.data,source.survey):
        check(false,"Survey grade refused without replacing original")
        return
    # This disposable, paused field has no gameplay/save loop.
    # Only the diagnostic replica replaces this one body's source collision.
    original.collision_layer = 0
    original.hide()
    var sky := field.find_children("*","WorldEnvironment",true,false).front() as WorldEnvironment
    var sun := field.find_children("*","DirectionalLight3D",true,false).front() as DirectionalLight3D
    check(sky!=null and sky.environment!=null and sky.environment.sky!=null and sun!=null,"Real generated WorldEnvironment and sun remain")
    for unit: TacticalUnit in field.units:
        if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            actor = unit
            break
    if not actor:
        check(false,"No real deployable friendly infantry")
        return
    body_shape = actor.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
    var capsule := body_shape.shape as CapsuleShape3D
    check(actor.kind=="infantry" and is_equal_approx(capsule.radius,.55) and is_equal_approx(capsule.height,2.2)
        and is_equal_approx(body_shape.position.y,1.2),"Unmodified production infantry capsule")
    var heightfield := field.find_children("HeightfieldTerrain","StaticBody3D",true,false).front() as StaticBody3D
    actor.add_collision_exception_with(heightfield)
    ignored_terrain.append(heightfield.get_rid())
    var relief_body: StaticBody3D = field.terrain_services.relief.body_node
    if is_instance_valid(relief_body) and relief_body!=heightfield:
        actor.add_collision_exception_with(relief_body)
        ignored_terrain.append(relief_body.get_rid())
    actor.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
    actor.floor_snap_length = .16
    actor.floor_constant_speed = true
    far_edge = source.data.size.z*.5
    var strip := shell.get_node("SurveyApproach") as CollisionShape3D
    floor_origin_y = float(strip.get_meta("threshold_y"))-.1
    start = Vector3(source.data.door_x,.30,far_edge+1.65)
    actor.global_position = shell.to_global(start)
    await settle(actor)
    check(actor.is_on_floor(),"Capsule settles on surveyed approach, not generated base collider")
    exterior_anchor = actor.global_position + Vector3.UP*.04
    var outward_rts: Transform3D = field.camera.global_transform
    field.hud.select_all(actor)
    toggle(field)
    verify_pose(field,"Yard")
    var forward := shell.global_basis*Vector3(0.,0.,-2.65)
    var crossed := await traverse_live(field,forward,far_edge,-1.15)
    await settle(actor)
    check(crossed.reached and crossed.crossings==1 and actor.is_on_floor()
        and absf(shell.to_local(actor.global_position).y-floor_origin_y)<.015,
        "Possessed unit crosses doorway continuously and idles on interior floor")
    # Use the real control adapter and camera, with a neutral presentation
    # stub so the diagnostic never creates first-person equipment.
    var inside := actor.global_transform
    if field.campaign.is_empty() and "--walkin-handoff-roundtrip" in OS.get_cmdline_user_args():
        roundtrip(field.map_seed,source)
    var identity := actor.tactical_id
    field.orders.leave()
    check(actor.global_transform.is_equal_approx(inside) and actor.tactical_id==identity and not actor.possessed
        and field.selected.has(actor) and field.camera.global_transform.is_equal_approx(outward_rts),
        "Indoor RTS handoff preserves same actor, transform, RTS selection and camera")
    toggle(field)
    verify_pose(field,"Indoor reacquire")
    check(actor.global_transform.is_equal_approx(inside),"Reacquiring FPS does not reposition the unit")
    var exited := await traverse_live(field,-forward,far_edge,1.60)
    check(exited.reached and exited.crossings==1,"Possessed unit exits in one bounded continuous sweep")

    actor.global_position = shell.to_global(start+Vector3(1.5,0,0))
    await settle(actor)
    var wall := await traverse_live(field,forward,far_edge,-1.15,false)
    check(not wall.reached and wall.crossings==0,"Facades stop the ordinary full-width capsule")
    actor.global_position = shell.to_global(start)
    await settle(actor)
    var again := await traverse_live(field,forward,far_edge,-1.15)
    check(again.reached,"Reached interior before simulated door closure")
    FIXTURE.box(shell,Vector3(source.data.door_x,FIXTURE.DOOR.y*.5,far_edge-FIXTURE.THICKNESS*.5),
        Vector3(FIXTURE.DOOR.x,FIXTURE.DOOR.y,FIXTURE.THICKNESS),StandardMaterial3D.new(),"ClosedDiagnosticDoor")
    await physics_frame
    var trapped := await traverse_live(field,-forward,far_edge,1.6)
    check(not trapped.reached and trapped.crossings==0,"Closed aperture blocks the attempted exit")
    # Negative first: the exact same validator must refuse a stand location
    # inside the known closed aperture.
    check(not clear_capsule(shell.to_global(Vector3(source.data.door_x,floor_origin_y,far_edge-.1))),
        "Blocked recovery destination rejected")
    var recovered := recover(field)
    check(recovered and not actor.possessed and field.orders.actor==null
        and actor.global_position.is_equal_approx(exterior_anchor),"Blocked exit cannot trap possession; validated exterior recovery")
    if recovered:
        await settle(actor)
        check(actor.is_on_floor(),"Recovered unit has real exterior support")
    # Simulate a separately blocked exterior anchor. Recovery must clear
    # control state without teleporting into the obstruction.
    actor.global_transform = inside
    toggle(field)
    FIXTURE.box(shell,shell.to_local(exterior_anchor)+Vector3.UP,
        Vector3(1.4,2.4,1.4),StandardMaterial3D.new(),"OccupiedExteriorAnchor")
    await physics_frame
    check(not recover(field) and field.orders.actor==null and not actor.possessed
        and actor.global_transform.is_equal_approx(inside),
        "Occupied recovery anchor refuses teleport and clears possession")
    print("Live field ",source.id," floor delta=",floor_origin_y," pass crossings=",crossed.crossings,"/",
        exited.crossings," blocked=",wall.crossings,"/",trapped.crossings," max step=",crossed.max_step,
        "/",exited.max_step," recovered=",recovered)

func toggle(field) -> void:
    var neutral := NeutralView.new()
    field.camera.add_child(neutral)
    field.orders.view = neutral
    field.orders.toggle()

func verify_pose(field, label: String) -> void:
    field.orders.camera_step(0.)
    check(field.orders.actor==actor and actor.possessed and field.orders.first_person
        and field.camera.global_position.is_equal_approx(actor.global_position+Vector3.UP*actor.kit.eye_height()),
        label+" real FPS camera follows actor pose")

func clear_capsule(feet: Vector3) -> bool:
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = body_shape.shape
    query.transform = Transform3D(Basis.IDENTITY,feet+body_shape.position)
    query.collision_mask = 1|2|4
    query.exclude = [actor.get_rid()] + ignored_terrain
    return shell.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func recover(field) -> bool:
    # Always release input before checking a possible ejection; if clearance
    # is unavailable the disposable runner reports failure and frees the field.
    field.orders.leave()
    if not clear_capsule(exterior_anchor):
        return false
    var ray := PhysicsRayQueryParameters3D.create(exterior_anchor+Vector3.UP*.35,
        exterior_anchor-Vector3.UP*.20,1,[actor.get_rid()] + ignored_terrain)
    var support := shell.get_world_3d().direct_space_state.intersect_ray(ray)
    if support.is_empty() or support.collider!=shell or support.normal.y<.90:
        return false
    actor.global_position = exterior_anchor
    actor.move_goal = actor.position
    actor.velocity = Vector3.ZERO
    return true


func traverse_live(field, travel: Vector3, plane: float, limit: float, center := true) -> Dictionary:
    var crossings := 0
    var reached := false
    var max_step := 0.0
    var max_camera_error := 0.0
    var dt := 1.0 / Engine.physics_ticks_per_second
    for i in 95:
        await physics_frame
        var before := actor.global_position
        var prior := shell.to_local(before)
        actor.velocity = Vector3(travel.x,maxf(-1.5,actor.velocity.y-9.8*dt),travel.z)
        actor.move_and_slide()
        field.orders.camera_step(0.0)
        var error: float = field.camera.global_position.distance_to(actor.global_position+Vector3.UP*actor.kit.eye_height())
        max_camera_error = maxf(max_camera_error,error)
        var after := shell.to_local(actor.global_position)
        max_step = maxf(max_step,before.distance_to(actor.global_position))
        if (prior.z>=plane)!=(after.z>=plane):
            crossings += 1
            check(center and absf(after.x)<=.08 and absf(after.y)<.25,"Crossing remains within the real aperture")
        if (limit<0 and after.z<=plane+limit) or (limit>0 and after.z>=plane+limit):
            reached = true
            break
    check(max_step<.09 and max_camera_error<.001,"Bounded grounded displacement and continuous native FPS eye")
    return {"reached":reached,"crossings":crossings,"max_step":max_step}





func roundtrip(seed: int, source: Dictionary) -> void:
    # Completely separate from the game's snapshots and SaveSystem.
    const PATH := "user://walkin_handoff_isolated_fixture.bin"
    var record := {"seed":seed,"lot":String(source.id),"profile":source.data.version,
        "local_position":shell.to_local(actor.global_position)}
    var writer := FileAccess.open(PATH,FileAccess.WRITE)
    if not writer:
        check(false,"Isolated fixture record is writable")
        return
    writer.store_var(record,false)
    writer.close()
    var reader := FileAccess.open(PATH,FileAccess.READ)
    if not reader:
        check(false,"Isolated fixture record is readable")
        return
    var decoded: Variant = reader.get_var(false)
    reader.close()
    if not decoded is Dictionary:
        check(false,"Isolated fixture record decodes to a dictionary")
        return
    var restored := restore_fixture_point(decoded,seed,source)
    check(restored.is_finite() and restored.distance_to(actor.global_position)<.04,
        "Exact stored lot/profile restores physically valid indoor position")
    var invalid := record.duplicate()
    invalid.profile = int(invalid.profile)+1
    check(restore_fixture_point(invalid,seed,source).is_equal_approx(exterior_anchor),
        "Unsupported fixture profile restores to validated yard")
    invalid = record.duplicate()
    invalid.lot = "OtherLot"
    check(restore_fixture_point(invalid,seed,source).is_equal_approx(exterior_anchor),
        "Mismatched lot restores to validated yard")
    invalid = record.duplicate()
    invalid.local_position = Vector3(source.data.size.x*.5-.12,floor_origin_y,0.)
    check(restore_fixture_point(invalid,seed,source).is_equal_approx(exterior_anchor),
        "Record with feet intersecting real wall restores to validated yard")
    print("Isolated fixture roundtrip: valid record, wrong profile, wrong lot, wall intersection")

func restore_fixture_point(record: Dictionary, seed: int, source: Dictionary) -> Vector3:
    if record.get("seed")==seed and record.get("lot")==String(source.id)         and record.get("profile")==source.data.version and record.get("local_position") is Vector3:
        var feet: Vector3 = record.local_position
        if feet.is_finite() and absf(feet.x)<source.data.size.x*.5 and absf(feet.z)<far_edge             and absf(feet.y-floor_origin_y)<.02:
            var stand := shell.to_global(feet)+Vector3.UP*.025
            if clear_capsule(stand) and fixture_supports(stand):
                return stand
    if clear_capsule(exterior_anchor) and fixture_supports(exterior_anchor):
        return exterior_anchor
    return Vector3.INF

func fixture_supports(feet: Vector3) -> bool:
    var ray := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.35,
        feet-Vector3.UP*.20,1,[actor.get_rid()] + ignored_terrain)
    var support := shell.get_world_3d().direct_space_state.intersect_ray(ray)
    return not support.is_empty() and support.collider==shell and support.normal.y>.90
