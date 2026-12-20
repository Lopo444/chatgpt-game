extends "res://tests/walkin_handoff_diagnostic.gd"

const LIVE := preload("res://src/tactical/generation/cottage_live_profile.gd")

func run() -> void:
    OS.set_environment("FIELD_PORTABLE","1")
    await campaign_case()
    print("Live Grade C failures: ",int(failed))
    quit(int(failed))

func exercise(field, source: Dictionary) -> void:
    for i in 4:
        await physics_frame
    var trial = field.live_cottage
    if LIVE.FLAG not in OS.get_cmdline_user_args():
        check(not trial,"Default campaign remains solid and uncertified")
        return
    check(trial and is_instance_valid(trial.shell),"Production field stages exact Grade C")
    if not trial:
        return
    check(trial.stock.name==source.id and trial.stock.collision_layer==1,"Canonical collision body remains stock")
    var canonical: Dictionary = {}
    for item: Dictionary in field.obstacles:
        if item.get("node")==trial.stock:
            canonical = item
            break
    var start: Vector3 = trial.stock.to_global(Vector3(0.,1.3,LIVE.LOT.z*.5+.2))
    var finish: Vector3 = trial.stock.to_global(Vector3(0.,1.3,LIVE.LOT.z*.5-.45))
    var left_start: Vector3 = trial.stock.to_global(Vector3(-LIVE.LOT.x*.5-.2,1.70,-.95))
    var left_finish: Vector3 = trial.stock.to_global(Vector3(-LIVE.LOT.x*.5+.45,1.70,-.95))
    var wall_from: Vector3 = trial.stock.to_global(Vector3(1.45,1.3,LIVE.LOT.z*.5+.2))
    var wall_into: Vector3 = trial.stock.to_global(Vector3(1.45,1.3,LIVE.LOT.z*.5-.45))
    check(trial.obstruction_for(canonical,start,finish).state==1
        and trial.obstruction_for(canonical,left_start,left_finish).state==1
        and trial.obstruction_for(canonical,wall_from,wall_into).state==2
        and trial.obstruction_for({},start,finish).state==0,"Exact validated optical apertures independent from actor collision")
    # Sample the original game obstruction caller without changing any hit
    # profile, impact effects or normal obstacle IDs.
    var item: Dictionary = {}
    for candidate: Dictionary in field.obstacles:
        if candidate.get("node")==trial.stock:
            item=candidate
            break
    check(not item.is_empty(),"Canonical lot record exists")
    if not item.is_empty():
        var virtual_shot := {"team":0,"type":"ball","seed":.5,"accuracy":1.,"damage":10.,"power":3.,"seat":-1,"breach":0}
        var door_origin: Vector3 = trial.stock.to_global(Vector3(0.,1.55,LIVE.LOT.z*.5+1.0))
        var wall_origin: Vector3 = trial.stock.to_global(Vector3(1.65,1.55,LIVE.LOT.z*.5+1.0))
        var forward: Vector3 = -trial.stock.global_basis.z.normalized()
        var steps: int = field.field_step
        field.field_step=0
        var open_effect: Dictionary = field.ballistics.trace(field,door_origin,forward*field.ballistics.rules.rounds.ball.speed,2.6,virtual_shot,[item])
        var wall_effect: Dictionary = field.ballistics.trace(field,wall_origin,forward*field.ballistics.rules.rounds.ball.speed,2.6,virtual_shot,[item])
        field.field_step=steps
        check(open_effect.wall==-1 and wall_effect.wall==field.obstacles.find(item),"Game obstruction caller uses actual opening and one canonical wall hit")
        check_window_boundary(field,trial,item)
    var invalid := LIVE.new()
    check(not invalid.prepare(field,"res://unavailable_grade_c_fixture.glb"),"Missing proof fails closed")
    for unit: TacticalUnit in field.units:
        if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            actor = unit
            break
    check(actor!=null,"Actual infantry")
    if not actor:
        return
    var mask := actor.collision_mask
    var entry_z := LIVE.LOT.z*.5
    var start_z := entry_z+3.64
    var point: Vector3 = trial.stock.to_global(Vector3(0.,0.,start_z))
    point.y = field.terrain_height_at(point)+.08
    actor.global_position = point
    field.hud.select_all(actor)
    toggle(field)
    field.orders.yaw = trial.stock.global_rotation.y
    check(is_instance_valid(trial.fitted_leaf),"Pinned Grade C split is bound to the live door")
    if is_instance_valid(trial.fitted_leaf):
        actor.global_position = trial.stock.to_global(Vector3(0.,0.,entry_z+1.65))
        actor.global_position.y = field.terrain_height_at(actor.global_position)+.08
        check(trial.mobility(actor),"Actor owns the scoped door and movement profile")
        await check_canceled_door_intents(field,trial,trial.fitted_leaf)
        field.direct.captured = true
        var interact:=InputEventKey.new()
        interact.keycode=KEY_E
        interact.pressed=true
        check(field.direct.handle(interact) and trial.pending_door_actor==actor,
            "The normal first-person E input queues the nearby door")
        await physics_frame
        trial.mobility(actor)
        await physics_frame
        check(not trial.fitted_leaf.is_open,"Live collision and fitted leaf closed")
        check(trial.obstruction_for(item,trial.stock.to_global(Vector3(0.,1.6,entry_z+1.)),
            trial.stock.to_global(Vector3(0.,1.6,entry_z-1.))).state==2,"Live closed leaf changes the same canonical obstruction")
        var blocked := await drive_live(field,trial,Vector2(0.,-1.),entry_z-.4,80)
        check(not blocked.reached,"Ordinary controller cannot walk through the closed leaf")
        actor.global_position = trial.stock.to_global(Vector3(0.,0.,entry_z+1.72))
        actor.global_position.y = field.terrain_height_at(actor.global_position)+.08
        check(trial.request_door(actor),"Nearby actor can reopen the oak leaf")
        await physics_frame
        trial.mobility(actor)
        await physics_frame
        check(trial.fitted_leaf.is_open,"Reopening clears the visual and physical doorway")
        actor.global_position = point
    # Ordinary input adapter and unit tick; only this test's positioning and
    # isolated clock differ from the actual player-controlled field.
    var inward := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.1)
    check(inward.reached and inward.max_step<.13 and inward.saw_support,"Ordinary tick crosses doorway onto physical floor")
    check(trial.overlaps_stock(actor) and actor.collision_mask==(mask|LIVE.LAYER),"Owned collision exception is scoped to the actual actor")
    var saved: Dictionary = field.snapshot_field()
    var saved_xyz: Array = saved.units[actor.tactical_id-1].pos
    var saved_global := actor.get_parent_node_3d().to_global(Vector3(saved_xyz[0],saved_xyz[1],saved_xyz[2]))
    check(trial.stock.to_local(saved_global).z>entry_z+1.,"Snapshot uses safe outside anchor without new schema")
    var outward := await drive_live(field,trial,Vector2(0.,1.),entry_z+3.35)
    check(outward.reached and outward.max_step<.13 and not trial.overlaps_stock(actor),"Ordinary tick crosses back outside continuously")
    var indoors_again := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.1)
    check(indoors_again.reached,"Second ingress works")
    var id := actor.tactical_id
    field.orders.leave()
    check(not actor.possessed and actor.tactical_id==id and not trial.overlaps_stock(actor) and actor.collision_mask==mask
        and not actor.get_collision_exceptions().has(trial.stock),"Direct-to-RTS returns same actor safely outside and removes exception")
    print("Live Grade C ordinary sweep ",inward," / ",outward)
    field.restore_field(saved)
    check(actor.global_position.distance_to(saved_global)<.035 and not trial.overlaps_stock(actor),
        "Ordinary restore reads stock-compatible outside anchor")
    # Same intended approach, shifted off the clear opening, must be blocked at the jamb.
    var wall_entry: Vector3 = trial.stock.to_global(Vector3(1.46,0.,entry_z+2.9))
    wall_entry.y = field.terrain_height_at(wall_entry)+.08
    actor.global_position = wall_entry
    field.hud.select_all(actor)
    toggle(field)
    field.orders.yaw = trial.stock.global_rotation.y
    var wall := await drive_live(field,trial,Vector2(0.,-1.),entry_z-.36,65)
    check(not wall.reached and trial.stock.to_local(actor.global_position).z>=entry_z+.48,
        "Ordinary capsule cannot enter through the adjacent solid wall")
    field.orders.leave()
    actor.global_position = point
    field.hud.select_all(actor)
    toggle(field)
    field.orders.yaw = trial.stock.global_rotation.y
    var before_retire := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.1)
    check(before_retire.reached,"Retirement case starts with actor actually inside")
    trial.retire(trial.stock)
    check(trial.obstruction_for(canonical,start,finish).state==0,"Retired profile declines optical queries")
    await physics_frame
    check(not is_instance_valid(trial.shell) and trial.stock.collision_layer==1
        and not trial.overlaps_stock(actor) and actor.collision_mask==mask,
        "Occupied retirement recovers actor and removes extra profile without touching canonical collider")
    field.orders.leave()


# Compare the authored reveal to the same in-game trace used by the indexed
# battlefield. These are synthetic segment probes against fictional geometry.
# A window stays open for this query; infantry still hits its solid pane.
func check_window_boundary(field, trial, canonical: Dictionary) -> void:
    var pose: Transform3D = trial.optical_pose
    var wall_x := -LIVE.LOT.x*.5
    var z_mid := -.96
    var y_mid := 1.715
    var delta := .005
    var probes := [
        ["header aperture", z_mid, 2.225-delta, false],
        ["wall above header", z_mid, 2.225+delta, true],
        ["sill aperture", z_mid, 1.205+delta, false],
        ["wall below sill", z_mid, 1.205-delta, true],
        ["far jamb aperture", -1.53+delta, y_mid, false],
        ["wall beside far jamb", -1.53-delta, y_mid, true],
        ["near jamb aperture", -.39-delta, y_mid, false],
        ["wall beside near jamb", -.39+delta, y_mid, true],
        ["corner aperture", -.39-delta, 2.225-delta, false],
        ["wall at outside corner", -.39+delta, 2.225+delta, true],
    ]
    var index: int = field.obstacles.find(canonical)
    check(index>=0,"The aperture belongs to one indexed canonical obstacle")
    var old_step: int = field.field_step
    var shot := {"team":0,"type":"ball","seed":.5,"accuracy":1.,"damage":10.,"power":3.,"seat":-1,"breach":0}
    for probe: Array in probes:
        var outside := pose * Vector3(wall_x-.28,probe[2],probe[1])
        var inside := pose * Vector3(wall_x+.55,probe[2],probe[1])
        for from_outside: bool in [true,false]:
            var from: Vector3 = outside if from_outside else inside
            var to: Vector3 = inside if from_outside else outside
            var solid: bool = probe[3]
            var geometry: Dictionary = trial.obstruction_for(canonical,from,to)
            check(geometry.state==(2 if solid else 1), "5 mm window boundary: " + probe[0])
            for indexed: bool in [false,true]:
                field.field_step = 1 if indexed else 0
                var velocity: Vector3 = from.direction_to(to)*field.ballistics.rules.rounds.ball.speed
                var result: Dictionary = field.ballistics.trace(field,from,velocity,from.distance_to(to),shot,[canonical])
                check(result.wall==(index if solid else -1),
                    "%s, canonical hit (indexed=%s, from outdoors=%s)" % [probe[0],indexed,from_outside])
    field.field_step = old_step
    # A diagonal that enters the reveal but runs into the jamb before reaching
    # the room must be blocked; testing the center plane alone misses that.
    var slant_from: Vector3 = pose * Vector3(wall_x-.12,y_mid,-.56)
    var slant_to: Vector3 = pose * Vector3(wall_x+.45,y_mid,-.26)
    var mid_fraction := .24/.57
    var mid_local := pose.affine_inverse() * slant_from.lerp(slant_to,mid_fraction)
    check(mid_local.z> -1.53 and mid_local.z< -.39,"The midplane alone predicts a clear opening")
    var slant: Dictionary = trial.obstruction_for(canonical,slant_from,slant_to)
    check(slant.get("state")==2 and slant.get("role")=="wall",
        "Oblique segment clips the thick jamb despite entering through the outer opening")
    print("Generated Grade C window calibration: 20 boundary and 40 game-trace checks, 5 mm offsets")


func drive_live(field, trial, axis: Vector2, desired: float, steps := 320) -> Dictionary:
    var result := {"reached":false,"max_step":0.,"saw_support":false}
    for i in steps:
        await physics_frame
        var before := actor.global_position
        field.orders.drive(axis,field.get_viewport().get_visible_rect().size*.5,false)
        actor.tick(1./60.,[],null,field.obstacles,field.battlefield_half,field)
        var p: Vector3 = trial.stock.to_local(actor.global_position)
        result.max_step = maxf(result.max_step,before.distance_to(actor.global_position))
        for j in actor.get_slide_collision_count():
            if actor.get_slide_collision(j).get_collider()==trial.shell and actor.get_slide_collision(j).get_normal().y>.7:
                result.saw_support = true
        if (axis.y<0 and p.z<=desired) or (axis.y>0 and p.z>=desired):
            result.reached = true
            break
    print("End local ",trial.stock.to_local(actor.global_position))
    return result

func check_canceled_door_intents(field, trial, leaf) -> void:
    var was_open: bool = leaf.is_open
    var e := InputEventKey.new()
    e.keycode=KEY_E
    e.pressed=true
    field.paused=false
    field.direct.focus(true)
    check(field.direct.handle(e) and trial.pending_door_actor==actor,"Door focus witness queues real E")
    field.direct.focus(false)
    await physics_frame
    trial.mobility(actor)
    await physics_frame
    check(leaf.is_open==was_open and trial.pending_door_actor==null,"Losing focus cancels a queued door without acting")
    if leaf.is_open!=was_open:
        trial.request_door(actor)
        trial.mobility(actor)
        await physics_frame
    field.direct.focus(true)
    var echo := InputEventKey.new()
    echo.keycode=KEY_E
    echo.pressed=true
    echo.echo=true
    field.direct.handle(echo)
    trial.mobility(actor)
    check(leaf.is_open==was_open and trial.pending_door_actor==null,"Held E does not rearm after focus returns")
    var release := InputEventKey.new()
    release.keycode=KEY_E
    field.direct.handle(release)
    check(field.direct.handle(e) and trial.pending_door_actor==actor,"Fresh E queues again before pause")
    field.paused=true
    field.direct.sync()
    check(trial.pending_door_actor==null,"Pause invalidates the queued door before resume")
    field.paused=false
    field.direct.sync()
    await physics_frame
    trial.mobility(actor)
    await physics_frame
    check(leaf.is_open==was_open and trial.pending_door_actor==null,"Paused door request does not fire on resume")
    # Keep the original positive test independent, including when stock fails.
    trial.pending_door_actor=null
    if leaf.is_open!=was_open:
        trial.request_door(actor)
        trial.mobility(actor)
        await physics_frame
    field.direct.handle(release)

    var original_position := actor.global_position
    check(field.direct.handle(e) and trial.pending_door_actor==actor,"Fresh door press queued before leaving range")
    actor.global_position = trial.stock.to_global(Vector3(0.,0.,trial.profile_size().z*.5+2.65))
    actor.global_position.y=field.terrain_height_at(actor.global_position)+.08
    await physics_frame
    trial.mobility(actor)
    check(leaf.is_open==was_open and trial.pending_door_actor==null,"Door no longer in reach must not toggle")
    actor.global_position=original_position
    field.direct.handle(release)
