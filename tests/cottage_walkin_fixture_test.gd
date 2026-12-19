extends "res://tests/rural_interior_layout_test.gd"

const FIXTURE := preload("res://src/tactical/generation/cottage_walkin_fixture.gd")

func run() -> void:
    if "--cottage-walkin-fixture" not in OS.get_cmdline_user_args():
        print("Walk-in diagnostic disabled; no world or fixture created.")
        quit(0)
        return
    var size := Vector3(7.,4.,7.)
    check(FIXTURE.profile(0,"lot",size,0.,.161).is_empty(),"Reject excess terrain span")
    check(FIXTURE.profile(0,"lot",size,.3,0.).is_empty(),"Reject mismatched doorway")
    check(FIXTURE.profile(0,"lot",size,0.,0.,0).is_empty(),"Reject unknown version")
    check(FIXTURE.make({})==null,"Incomplete profile never creates a collider")
    var quick = FIELD.instantiate()
    quick.map_size = "local"
    quick.map_seed = 442217
    quick.strategic_region_metadata = ""
    root.add_child(quick)
    quick.set_process(false)
    quick.set_physics_process(false)
    var q := accepted(quick)
    quick.free()

    var main := MAIN.instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system = SaveSystem.new("user://cottage_walkin_diagnostic")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    check(game.order_formation(FORMATION,SITE),"Campaign route accepted")
    check(game.negotiate("gbr","war"),"Campaign engagement unlocked")
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),
        game.game_state.simulation_unix_time)
    var c := {}
    if game.intercept(FORMATION):
        var field = game.battle_host.field
        field.set_process(false)
        field.set_physics_process(false)
        c = accepted(field)
    main.free()
    await traverse(q,"Quick")
    await traverse(c,"Campaign")
    print("Walk-in diagnostic failures: ",int(failed))
    quit(int(failed))

func accepted(field) -> Dictionary:
    for entry: Dictionary in field.obstacles:
        if not entry.has("garrison"):
            continue
        var body: StaticBody3D = entry.node
        var art := false
        for child in body.get_children():
            if child.has_meta("rural_facade_id"):
                art = true
        if not art:
            continue
        var collider := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
        var shape := collider.shape as BoxShape3D
        var size := shape.size
        var sample_min := INF
        var sample_max := -INF
        for ix in range(-2,3):
            for iz in range(-2,4):
                var p := body.to_global(Vector3(size.x*ix*.25,0,size.z*iz*.25))
                var y: float = field.terrain_height_at(p)
                sample_min = minf(sample_min,y)
                sample_max = maxf(sample_max,y)
        for marker: Vector3 in entry.garrison.entrances:
            var offset := body.basis.inverse()*marker if field.battlefield_generator.district else marker
            if offset.z<size.z*.5 or offset.z>size.z*.5+2.:
                continue
            var data := FIXTURE.profile(field.map_seed,String(body.name),size,offset.x,sample_max-sample_min)
            if data.is_empty():
                continue
            check(data==FIXTURE.profile(field.map_seed,String(body.name),size,offset.x,sample_max-sample_min),
                "Same accepted body and seed derive identical profile")
            check(not collider.disabled and body.collision_layer==1,"Original source remains a solid live building")
            var survey := PackedVector3Array()
            for row in FIXTURE.SURVEY_ROWS:
                for col in FIXTURE.SURVEY_COLUMNS:
                    var point := Vector3((col-5)*.5,0.,size.z*.5+FIXTURE.YARD_START+row*.25)
                    var world := body.to_global(point)
                    point.y = field.terrain_height_at(world)-body.global_position.y
                    survey.append(point)
            return {"id":body.name,"basis":body.global_basis,"data":data,
                "terrain_span":sample_max-sample_min,"survey":survey}
    return {}

func traverse(source: Dictionary, label: String) -> void:
    check(not source.is_empty(),label+" has a genuinely accepted flat compact cottage")
    if source.is_empty():
        return
    var fixture := FIXTURE.make(source.data)
    check(fixture!=null,label+" builds detached segmented shell")
    if not fixture:
        return
    check(not FIXTURE.fit_grade(fixture,source.data,source.survey),
        "Detached replica cannot partially activate surveyed geometry")
    root.add_child(fixture)
    var floor := fixture.get_node("InteriorFloor") as CollisionShape3D
    var floor_before := floor.position
    check(not FIXTURE.fit_grade(fixture,source.data,PackedVector3Array())
        and fixture.get_node_or_null("SurveyApproach")==null and floor.position==floor_before,
        "Missing survey is a no-mutation fallback")
    if not FIXTURE.fit_grade(fixture,source.data,source.survey):
        check(false,label+" surveyed threshold did not pass slope/geometry preflight")
        fixture.free()
        return
    var strip := fixture.get_node("SurveyApproach") as CollisionShape3D
    var faces := (strip.shape as ConcavePolygonShape3D).get_faces()
    for point: Vector3 in source.survey:
        check(faces.has(point),"Every surveyed point survives into collision faces")
    check(not FIXTURE.fit_grade(fixture,source.data,source.survey),"Duplicate approach refused")
    var threshold: float = strip.get_meta("threshold_y")

    fixture.basis = source.basis
    var actor := CharacterBody3D.new()
    actor.collision_layer = 2
    actor.collision_mask = 1|2|4
    var collider := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = .55
    capsule.height = 2.2
    collider.shape = capsule
    collider.position.y = 1.2
    actor.add_child(collider)
    root.add_child(actor)
    var half_depth: float = source.data.size.z*.5
    var door_x: float = source.data.door_x
    actor.floor_snap_length = .16
    actor.floor_constant_speed = true
    var start := Vector3(door_x,.32,half_depth+1.60)
    actor.global_position = fixture.to_global(start)
    await settle(actor)
    var yard_y := fixture.to_local(actor.global_position).y
    check(actor.is_on_floor() and yard_y<start.y-.08,label+" drops and settles onto actual yard strip")
    var step := fixture.global_basis*Vector3(0.,0.,2.65)
    var entered := await grounded_sweep(actor,fixture,-step,half_depth,-1.15)
    check(entered.crossings==1 and entered.reached,label+" continuous ground-following sweep enters once")
    await settle(actor)
    check(actor.is_on_floor() and absf(fixture.to_local(actor.global_position).y-(threshold-.1))<.015,
        label+" gravity settles capsule on modeled interior floor")
    var exited := await grounded_sweep(actor,fixture,step,half_depth,1.5)
    await settle(actor)
    check(exited.crossings==1 and exited.reached and actor.is_on_floor(),label+" continuous sweep exits to yard")
    actor.global_position = fixture.to_global(start+Vector3(1.5,0,0))
    await settle(actor)
    var wall := await grounded_sweep(actor,fixture,-step,half_depth,-1.15,false)
    check(not wall.reached and wall.crossings==0,label+" adjacent facade blocks grounded capsule")
    actor.global_position = fixture.to_global(start)
    FIXTURE.box(fixture,Vector3(door_x,FIXTURE.DOOR.y*.5,half_depth-FIXTURE.THICKNESS*.5),
        Vector3(FIXTURE.DOOR.x,FIXTURE.DOOR.y,FIXTURE.THICKNESS),StandardMaterial3D.new())
    await settle(actor)
    var closed := await grounded_sweep(actor,fixture,-step,half_depth,-1.15)
    check(not closed.reached and closed.crossings==0,label+" closed opening blocks grounded capsule")
    print(label," ",source.id," surveyed vertices=",source.survey.size()," threshold=",threshold,
        " gravity-settled yard origin=",yard_y," crossings=",entered.crossings,"/",exited.crossings,
        "/",closed.crossings," wall=",wall.crossings," max steps=",entered.max_step,"/",exited.max_step)
    actor.free()
    fixture.free()
    check(not is_instance_valid(fixture),"Freed replica leaves no standing grade or collision object")

func settle(actor: CharacterBody3D) -> void:
    actor.velocity = Vector3.ZERO
    for i in 23:
        await physics_frame
        actor.velocity = Vector3(0.,maxf(-3.,actor.velocity.y-9.8/Engine.physics_ticks_per_second),0.)
        actor.move_and_slide()

func grounded_sweep(actor: CharacterBody3D, fixture: Node3D, travel: Vector3, plane: float,
        limit: float, center := true) -> Dictionary:
    var crossings := 0
    var reached := false
    var longest := 0.0
    for i in 95:
        await physics_frame
        var before := actor.global_position
        var prior := fixture.to_local(before)
        actor.velocity = Vector3(travel.x,maxf(-1.5,actor.velocity.y-9.8/Engine.physics_ticks_per_second),travel.z)
        actor.move_and_slide()
        var after := fixture.to_local(actor.global_position)
        longest = maxf(longest,before.distance_to(actor.global_position))
        check(before.distance_to(actor.global_position)<.09,"Bounded grounded per-frame displacement")
        # One centerline crossing is expected, with no vertical bypass.
        if (prior.z>=plane)!=(after.z>=plane):
            crossings += 1
            check(center and absf(after.x)<=.08 and absf(after.y)<.25,"Crossing goes through threshold")
        if (limit<0 and after.z<=plane+limit) or (limit>0 and after.z>=plane+limit):
            reached = true
            break
    return {"reached":reached,"crossings":crossings,"max_step":longest}
