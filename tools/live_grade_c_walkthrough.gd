extends SceneTree
## Explicit, isolated playable entry using the real Campaign field/input path.
const MAIN := preload("res://scenes/main.tscn")
const COTTAGE_ORDER := preload("res://src/tactical/generation/cottage_indoor_order_service.gd")
const COTTAGE_REVIEW := preload("res://src/tactical/generation/cottage_indoor_order_review.gd")
const FORMATION := "formation_usa_line"
const OTHER := "formation_gbr_line"
const SITE := Vector2(-121.49,38.58)

func _initialize() -> void:
    run.call_deferred()

func fail(reason: String) -> void:
    printerr("Grade C walkthrough: ",reason)
    quit(2)

func run() -> void:
    var args := OS.get_cmdline_user_args()
    var dry := "--walkthrough-dry-run" in args
    var headless := DisplayServer.get_name()=="headless"
    if "--cottage-walkthrough" not in args or "--live-grade-c-cottage" not in args \
            or OS.get_environment("FIELD_PORTABLE")!="1" or dry!=headless:
        fail("Requires FIELD_PORTABLE=1 and both opt-in flags; add --walkthrough-dry-run for headless only.")
        return
    var main := MAIN.instantiate()
    var use_cottage_order := COTTAGE_ORDER.FLAG in args
    if use_cottage_order:
        main.get_node("GameManager").set_script(preload("res://tools/estate_review_game_manager.gd"))
    root.add_child(main)
    current_scene = main
    var game: GameManager = main.get_node("GameManager")
    # This tool never loads or writes the ordinary campaign save.
    game.save_system = SaveSystem.new("user://grade_c_playable_walkthrough")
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
        fail("The exact furnished collision profile failed validation; no walkthrough substituted.")
        return
    await physics_frame
    var trial = field.live_cottage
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
    if use_cottage_order:
        approach=trial.stock.to_global(Vector3(0.,0.,trial.profile_size().z*.5+1.65))
        approach.y=field.terrain_height_at(approach)+.08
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
    field.feedback = "Cottage walkthrough: V to take control; Space to resume; WASD to walk; E at the door."
    print("Grade C playable walkthrough ready: ",trial.stock.name," actor=",actor.tactical_id,
        " checked approach=",approach," controls=V/Space/WASD/E")
    var panel: CanvasLayer
    if use_cottage_order:
        panel=COTTAGE_REVIEW.new()
        panel.field=field
        panel.infantry=actor
        field.add_child(panel)
    if dry:
        if panel and "--cottage-order-ui-test" in args:
            await exercise_cottage_order(game,field,trial,panel,"--cottage-order-cancel-test" in args)
        else:
            quit(0)

func exercise_cottage_order(game: GameManager, field, trial, panel, cancel: bool) -> void:
    var actor: TacticalUnit = panel.infantry
    var mask := actor.collision_mask
    panel.action.pressed.emit()
    var seen := false
    for i in 1000:
        await physics_frame
        if (cancel and trial.overlaps_stock(actor) and panel.controller.phase==panel.ORDER.Phase.ENTER) \
                or (not cancel and panel.controller.phase==panel.ORDER.Phase.HOLD):
            seen=field.has_meta(panel.LOCK) and not game.save_game(3) and not game.load_game(3)
            panel.return_button.pressed.emit()
            break
        if not panel.is_physics_processing():
            break
    if not seen:
        fail("Cottage button did not admit an actor safely: "+panel.notice.text)
        return
    for i in 1000:
        await physics_frame
        if panel.finished or not panel.is_physics_processing():
            break
    if not panel.finished or panel.controller.cancelled!=cancel or field.has_meta(panel.LOCK) \
            or actor.collision_mask!=mask or trial.overlaps_stock(actor) or actor.get_collision_exceptions().has(trial.stock):
        fail("Cottage button could not release the actor after return: "+panel.notice.text)
        return
    print("Cottage order UI verified: GeneratedBuilding_70, cancelled=",cancel)
    current_scene.queue_free()
    for i in 3:
        await process_frame
    quit(0)
