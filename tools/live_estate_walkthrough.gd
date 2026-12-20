extends SceneTree
## Explicit, isolated playable entry using the real Campaign field/input path.
const MAIN := preload("res://scenes/main.tscn")
const SESSION_GAME := preload("res://tools/estate_review_game_manager.gd")
const REVIEW_HANDOFF := preload("res://src/tactical/generation/scoped_review_handoff.gd")
const STAGING := preload("res://src/tactical/generation/estate_rts_entry_staging.gd")
const PAIR := preload("res://src/tactical/generation/estate_rts_pair_review.gd")
const MARKER := preload("res://src/tactical/generation/estate_review_staging_marker.gd")
const FORMATION := "formation_usa_line"
const OTHER := "formation_gbr_line"
const SITE := Vector2(-121.49,38.58)

func _initialize() -> void:
    run.call_deferred()

func fail(reason: String) -> void:
    printerr("Estate walkway: ",reason)
    quit(2)

func run() -> void:
    var args := OS.get_cmdline_user_args()
    var dry := "--walkthrough-dry-run" in args
    var headless := DisplayServer.get_name()=="headless"
    if "--estate-walkthrough" not in args or "--live-estate-entry" not in args \
            or OS.get_environment("FIELD_PORTABLE")!="1" or dry!=headless:
        fail("Requires FIELD_PORTABLE=1 and both opt-in flags; add --walkthrough-dry-run for headless only.")
        return
    Engine.set_meta(&"meridian_estate_isolated_walkthrough",true)
    var main := MAIN.instantiate()
    var game_node := main.get_node("GameManager")
    game_node.set_script(SESSION_GAME)
    var game := game_node as GameManager
    # This tool never loads or writes the ordinary campaign save.
    game.save_system = SaveSystem.new("user://estate_playable_walkthrough")
    root.add_child(main)
    current_scene = main
    game.start_new_game("usa")
    await process_frame
    if not game.order_formation(FORMATION,SITE) or not game.negotiate("gbr","war"):
        fail("California fixture route could not initialize.")
        return
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),
        game.game_state.simulation_unix_time)
    if not game.intercept(FORMATION) or not is_instance_valid(game.battle_host):
        fail("California campaign field could not initialize.")
        return
    var host = game.battle_host
    var field = host.field
    game.enter_battle(host.key)
    game.set_paused(true)
    for i in 20:
        await physics_frame
        if is_instance_valid(field) and field.live_cottage:
            break
    if not is_instance_valid(field) or not field.live_cottage:
        fail("The exact estate collision profile failed validation; no walkthrough substituted.")
        return
    await physics_frame
    var trial = field.live_cottage
    if trial.stock.name!="GeneratedBuilding_69":
        fail("Unexpected generated lot; the ordinary map is unchanged.")
        return
    field.orders = REVIEW_HANDOFF.new(field)
    var want_pair := STAGING.PAIR_FLAG in args
    if want_pair and (STAGING.FLAG not in args or "--estate-generated-furnishings" not in args):
        fail("Pair review requires the staged furnished estate.")
        return
    if not want_pair:
        preload("res://src/tactical/generation/estate_rts_review_button.gd").install(field)
    var actor: TacticalUnit
    for unit: TacticalUnit in field.units:
        if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            actor = unit
            break
    if not actor:
        fail("No existing friendly infantry to use.")
        return
    var approach: Vector3 = trial.find_yard(actor)
    if not approach.is_finite():
        fail("No collider-checked native-ground doorstep placement.")
        return
    var pair: CanvasLayer
    if want_pair:
        pair = setup_pair(field,trial,actor,approach)
        if not pair:
            fail("Could not certify two separate preview spawn points.")
            return
        approach=actor.global_position
    # Setup in this disposable walkthrough only; no normal Campaign spawn change.
    actor.global_position = approach
    actor.move_goal = actor.position
    actor.velocity = Vector3.ZERO
    field.hud.select_all(actor)
    var direction: Vector3 = trial.stock.global_position - approach
    field.camera_position = approach+Vector3.UP*8. - direction.normalized()*7.
    field.camera_yaw = atan2(-direction.x,-direction.z)
    field.camera_pitch = -.55
    field._update_camera()
    field.feedback = "Pair review: V, Space, E to open. V back to RTS, then pause and choose Enter estate." if pair else "Estate movement walkthrough: V to take control; Space to resume; WASD to walk; E at the door."
    print("Estate playable walkthrough ready: ",trial.stock.name," actor=",actor.tactical_id,
        " checked approach=",approach," controls=V/Space/WASD/E")
    if dry:
        if pair and "--estate-pair-ui-test" in args:
            await exercise_pair(game,field,trial,pair,"--estate-pair-cancel-test" in args)
        else:
            quit(0)

func setup_pair(field, trial, lead: TacticalUnit, yard: Vector3) -> CanvasLayer:
    var rear: TacticalUnit
    for unit: TacticalUnit in field.units:
        if unit!=lead and unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            rear=unit
            break
    if not rear:
        return null
    var point := MARKER.certified_point(trial,lead)
    if not point.is_finite() or point.distance_to(yard)<1.35:
        return null
    var front: float = trial.profile_size().z*.5
    var rear_local: Vector3 = trial.stock.to_local(yard)
    if absf(rear_local.x)>.1 or rear_local.z>front+4.95:
        return null
    for unit: TacticalUnit in [lead,rear]:
        var loc: Vector3 = point+Vector3.UP*.08 if unit==lead else yard
        var nodes := unit.find_children("*","CollisionShape3D",false,false)
        if nodes.size()!=1 or not nodes[0].shape is CapsuleShape3D:
            return null
        var query := PhysicsShapeQueryParameters3D.new()
        query.shape=nodes[0].shape
        query.transform.origin=loc+nodes[0].position
        query.exclude=[unit.get_rid(),trial.stock.get_rid()]
        query.collision_mask=2|4|STAGING.ESTATE.LAYER
        if not unit.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
            return null
    lead.global_position=point+Vector3.UP*.08
    rear.global_position=yard
    rear.move_goal=rear.position
    rear.velocity=Vector3.ZERO
    var panel := PAIR.new()
    panel.name="EstateRTSPairReview"
    panel.field=field
    panel.members.assign([lead,rear])
    field.add_child(panel)
    return panel


func exercise_pair(game: GameManager, field, trial, panel, cancel: bool) -> void:
    var lead: TacticalUnit = panel.members[0]
    var rear: TacticalUnit = panel.members[1]
    var masks := [lead.collision_mask,rear.collision_mask]
    var poses := [lead.global_position,rear.global_position]
    panel.action.pressed.emit()
    for i in 4:
        await physics_frame
    if panel.step!=PAIR.Step.IDLE or poses!=[lead.global_position,rear.global_position]:
        fail("Closed-door pair order was not refused without movement.")
        return
    field.orders.toggle()
    if not trial.mobility(lead) or not trial.request_door(lead):
        fail("Normal door interaction did not accept the lead unit.")
        return
    await physics_frame
    trial.mobility(lead)
    await physics_frame
    field.orders.leave()
    panel.action.pressed.emit()
    var observed := false
    var froze := false
    for i in 2000:
        await physics_frame
        if panel.step==PAIR.Step.ENTER and panel.index==1 and trial.overlaps_stock(rear) and cancel:
            panel.return_button.pressed.emit()
            observed=true
            break
        if panel.step==PAIR.Step.HOLD and not cancel:
            observed=trial.overlaps_stock(lead) and trial.overlaps_stock(rear) and lead.global_position.distance_to(rear.global_position)>1.12
            panel.return_button.pressed.emit()
            break
        if panel.step==PAIR.Step.ENTER and panel.index==0 and trial.overlaps_stock(lead) and not froze and not cancel:
            froze=true
            if game.save_game(3) or game.load_game(3):
                fail("Active route did not block save or load.")
                return
            trial._backing.collision_layer=2
            var before := lead.global_position
            for frame in 4:
                await physics_frame
            if not before.is_equal_approx(lead.global_position) or not field.has_meta(panel.LOCK) or not game.is_paused() or panel.action.disabled:
                fail("Unsafe doorway did not hold movement and retain the review lock.")
                return
            trial._backing.collision_layer=0
            panel.action.pressed.emit()
        if panel.done or (not panel.is_physics_processing() and panel.step!=PAIR.Step.HOLD):
            break
    if not observed or (not froze and not cancel):
        fail("Pair order could not complete admission: "+panel.notice.text+"; step="+str(panel.step)+"; index="+str(panel.index)+"; waypoint="+str(panel.waypoint))
        return
    for i in 2000:
        await physics_frame
        if panel.done:
            break
        if not panel.is_physics_processing():
            break
    var restored: bool = panel.done and panel.cancelled==cancel and not field.has_meta(panel.LOCK) \
        and lead.collision_mask==masks[0] and rear.collision_mask==masks[1] \
        and not lead.get_collision_exceptions().has(trial.stock) and not rear.get_collision_exceptions().has(trial.stock) \
        and not trial.overlaps_stock(lead) and not trial.overlaps_stock(rear)
    if not restored:
        fail("Pair review could not return safely: "+panel.notice.text)
        return
    print("Estate pair UI verified: two real actors, safe return; cancelled=",cancel)
    quit(0)
