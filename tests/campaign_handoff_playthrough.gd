extends SceneTree
## Runs the canonical campaign and tactical UI with an isolated save fixture.
const FORMATION := "formation_usa_line"
const OTHER := "formation_gbr_line"
const SITE := Vector2(-121.49,38.58)
var failed := false
var output := ""
var do_render := false
var before := false

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, note: String) -> void:
    if not ok and not failed:
        fail(note)

func fail(note: String) -> void:
    printerr(note)
    failed = true

func key(code: Key, echo := false) -> InputEventKey:
    var e := InputEventKey.new()
    e.keycode = code
    e.pressed = true
    e.echo = echo
    return e

func draw_sample(name: String, f) -> void:
    if not do_render:
        return
    var unit_count: int = f.units.size() if is_instance_valid(f) else 0
    var intervals := PackedFloat64Array()
    for i in 110:
        var start := Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        if i>=20:
            intervals.append((Time.get_ticks_usec()-start)*.001)
    intervals.sort()
    print("FRAME ",name," median_ms=",intervals[45]," p95_ms=",intervals[84]," units=",unit_count)
    var img := root.get_texture().get_image()
    assert(img.save_png(output.path_join(name+".png"))==OK)
    img.resize(800,450,Image.INTERPOLATE_LANCZOS)
    img.save_png(output.path_join(name+"_small.png"))

func run() -> void:
    var args := OS.get_cmdline_user_args()
    before = "--baseline-loop" in args
    do_render = DisplayServer.get_name()!="headless" and "--capture-loop" in args
    if do_render:
        root.borderless = true
        root.size = Vector2i(1920,1080)
        DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
        Engine.max_fps = 0
        output = OS.get_environment("MERIDIAN_CAPTURES")
        if output.is_empty():
            output = ProjectSettings.globalize_path("user://campaign_loop_captures")
        DirAccess.make_dir_recursive_absolute(output)
    var main = load("res://scenes/main.tscn").instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    var ui = main.get_node("MainUI")
    game.save_system = SaveSystem.new("user://campaign_loop_fixture")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    await process_frame
    var reports: Array[String] = []
    game.battle_report.connect(func(message: String): reports.append(message))
    check(game.order_formation(FORMATION,SITE),"Campaign formation deployed")
    check(game.negotiate("gbr","war"),"Fixture diplomatic state")
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),
        game.game_state.simulation_unix_time)
    if not game.intercept(FORMATION):
        fail("Could not enter the campaign engagement")
        main.free()
        quit(1)
        return
    var host = game.battle_host
    var id: String = host.key
    var field = host.field
    field.set_process(false)
    field.set_physics_process(false)
    game.enter_battle(id)
    await process_frame
    await process_frame
    check(host.visible and not ui.visible,"Campaign entry shows the field and hides the strategic UI")
    var infantry: Array = field.units.filter(func(u):return u.kind=="infantry" and u.team==0 and u.deployed())
    check(infantry.size()>=2,"Expected an available starting squad")
    if infantry.size()<2:
        main.free()
        quit(1)
        return
    var one = infantry[0]
    field.hud.select_all(one)
    field._unhandled_input(key(KEY_T))
    var squad: Array = field.selected.duplicate()
    check(squad.size()>=2,"Squad key creates a group selection")
    if squad.size()<2:
        main.free()
        quit(1)
        return
    var other = squad[1]
    field.camera_position = one.position+Vector3(0,40,28)
    field.camera_pitch = -.98
    field.camera_yaw = 0.
    field._update_camera()
    var before_camera: Transform3D = field.camera.global_transform
    var click := InputEventMouseButton.new()
    click.button_index = MOUSE_BUTTON_RIGHT
    click.pressed = true
    var goal: Vector3 = one.position + Vector3(7,0,-20)
    goal.y = field.terrain_height_at(goal)
    click.position = field.camera.unproject_position(goal)
    field._unhandled_input(click)
    check(not other.path.is_empty(),"The right-click input assigned the squadmate a path")
    var planned: Array = other.path.duplicate()
    var original_lead_id: int = one.tactical_id
    var lead_remaining: Array = one.path.slice(one.path_index)
    field.hud.refresh(1.)
    await draw_sample("01_command",field)

    game.set_paused(true)
    field.direct.focused = true
    field._unhandled_input(key(KEY_V))
    check(field.orders.actor==one and field.selected==[one],"V switches to the selected lead unit")
    check(other.path==planned,"Possession preserves other squadmates' orders")
    if not before:
        check(not lead_remaining.is_empty() and one.path.is_empty()
            and game.save_game(3),"Save a valid parked Move while still controlling the lead")
        check(field.orders.actor==one and one.path.is_empty(),
            "Saving the parked route does not change live direct authority")
    if before:
        print("BASELINE V leaves campaign paused: ",game.is_paused())
        game.set_paused(true)
        host._input(key(KEY_SPACE))
        print("BASELINE Space resumes from direct mode: ",not game.is_paused())
        game.set_paused(false)
    else:
        check(game.is_paused() and field.paused and not field.direct.captured,
            "Choosing direct control must not resume a paused campaign")
        field.hud.refresh(1.)
        check(field.hud.control_badge.text.contains("PAUSED"),"The direct camera shows PAUSED and a resume hint")
        host._input(key(KEY_SPACE))
        check(not game.is_paused() and not field.paused and field.direct.captured,"Space resumes inside direct control")
        host._input(key(KEY_SPACE,true))
        check(not game.is_paused(),"Holding Space cannot flip pause again")
    field.hud.refresh(1.)
    await draw_sample("02_direct",field)
    if not before:
        host._input(key(KEY_SPACE))
        check(game.is_paused() and not field.direct.captured,"Space pauses and releases the pointer in direct view")
        field.hud.refresh(1.)
        await draw_sample("03_direct_paused",field)
        host._input(key(KEY_SPACE))
    # Keep gameplay live for a small real-time segment, then inspect the former group.
    field.set_process(true)
    field.set_physics_process(true)
    var before_walk: Vector3 = one.position
    host._input(key(KEY_W))
    for i in 35:
        await physics_frame
    if do_render:
        await draw_sample("04_active_roster",field)
    var stop := key(KEY_W)
    stop.pressed = false
    host._input(stop)
    field.set_physics_process(false)
    field.set_process(false)
    check(one.position.distance_to(before_walk)>.05,"Direct control moved through live fixed-step input")
    check(other.intent.is_finite() or other.path==planned,"Squadmate retained its independent move")
    host._input(key(KEY_V))
    check(field.orders.actor==null and not field.direct.captured,"V releases direct control")
    check(field.selected==squad and field.camera.global_transform.is_equal_approx(before_camera),
        "The camera and selection return to the command view")
    field.hud.refresh(1.)
    await draw_sample("05_back_to_command",field)
    if not before:
        host._input(key(KEY_SPACE))
        check(game.is_paused(),"Space pauses the foreground RTS field once")
        host._input(key(KEY_SPACE))
        check(not game.is_paused(),"Space resumes the foreground RTS field once")
    if not before:
        # Return to Earth and reopen via the same strategic action used by players.
        game.set_paused(true)
        var elapsed: float = field.time_elapsed
        for node in host.get_children():
            if node is Button and node.text=="Return to Earth":
                node.pressed.emit()
                break
        await process_frame
        check(not host.visible and ui.visible and game.is_paused(),"Return to Earth changed pause state")
        ui.map_view.operations.battle_key = id
        ui._command("Intercept")
        await physics_frame
        await physics_frame
        check(host.visible and game.is_paused() and field.paused and field.time_elapsed==elapsed,
            "Strategic reopen resumed a paused fight")
        field.hud.select_all(one)
        field._unhandled_input(key(KEY_V))
        check(field.orders.actor==one,"Failed to stage direct authority before repeated view entry")
        game.enter_battle(id)
        check(field.orders.actor==one and game.is_paused(),"Repeated foreground entry dropped direct authority")
        field.orders.leave()
        host._input(key(KEY_SPACE))
        check(not game.is_paused() and not field.paused,"Only an explicit clock command should resume")
    check(game.save_game(1),"A scratch mid-battle save works")
    var ended := preload("res://tests/withdrawal_steps.gd").complete(game,id)
    check(ended and not game.battle_hosts.has(id),"The battle resolves through a real withdrawal")
    check(ui.visible and not reports.is_empty(),"The campaign shows the outcome")
    var result: Dictionary = game.game_state.last_engagement
    check(result.get("participants",[]).has(FORMATION),"The returned campaign records the player formation")
    check(game.save_game(2),"A scratch outcome save works")
    if do_render:
        await draw_sample("06_campaign_outcome",null)
    if not before:
        var loaded: bool = game.load_game(3)
        check(loaded and game.battle_hosts.has(id),"Reopen the on-disk campaign saved during a stationary peek")
        if loaded and game.battle_hosts.has(id):
            var resumed = game.battle_hosts[id].field
            var returned: TacticalUnit = resumed.units[original_lead_id-1]
            check(resumed.orders.actor==null and not returned.possessed and returned.task=="Advance"
                and returned.path==lead_remaining,"Campaign load restores the exact plain route without inheriting direct control")
    main.free()
    for i in 3:
        await process_frame
    print("Campaign loop ", "failed" if failed else "passed.")
    quit(int(failed))
