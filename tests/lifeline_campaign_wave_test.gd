extends SceneTree
const ENTRY := preload("res://src/tactical/entry_zone.gd")
const ENG := preload("res://src/military/engagement.gd")
const LEAD := "formation_usa_line"
const SUPPORT := "formation_usa_mobile"
const ENEMY := "formation_gbr_line"
const SITE := Vector2(-121.49,38.58)
var faults := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, what: String) -> void:
    if not ok:
        faults += 1
        printerr(what)

func solid_cover(field, center := Vector3.ZERO, size := Vector3.ZERO) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    var collider := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = size if size!=Vector3.ZERO else Vector3(field.battlefield_half*4.,200.,field.battlefield_half*4.)
    collider.shape = box
    body.add_child(collider)
    field.add_child(body)
    body.position = center
    return body

func sync_world() -> void:
    await physics_frame
    await physics_frame

func state(game: GameManager, field, key: String) -> Array:
    var r: Dictionary = game.game_state.battles[key]
    var reserve: Dictionary = game.game_state.formations[SUPPORT]
    return [r.participants.duplicate(),r.counters.size(),field.units.size(),
        reserve.personnel,reserve.equipment.duplicate(true),float(reserve.supply),float(field.objectives.command_points[0])]

func run() -> void:
    var main = load("res://scenes/main.tscn").instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system = SaveSystem.new("user://lifeline_fixture")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    await process_frame
    var ok := game.order_formation(LEAD,SITE) and game.order_formation(SUPPORT,SITE-Vector2(.06,0))
    ok = ok and game.negotiate("gbr","war")
    GameState.Forces.settle(game.game_state.formations[ENEMY],game.formation_location(LEAD),game.game_state.simulation_unix_time)
    ok = ok and game.intercept(LEAD)
    if not ok:
        printerr("Could not open ordinary campaign battle")
        main.free()
        quit(2)
        return
    var host = game.battle_host
    var key: String = host.key
    var field = host.field
    field.set_physics_process(false)
    game.set_paused(true)
    if not game.reinforce(key,SUPPORT):
        printerr("Could not dispatch the actual campaign support formation")
        main.free()
        quit(2)
        return
    var s := game.game_state
    var eta: int = s.battles[key].waves[SUPPORT].arrival
    check(not game.deploy_support(key,0,SUPPORT) and s.simulation_unix_time<eta,"En-route wave cannot deploy early")
    check(game.save_game(1) and game.load_game(1),"Persist the real wave in transit")
    s = game.game_state
    host = game.battle_hosts[key]
    field = host.field
    field.set_physics_process(false)
    check(s.battles[key].waves[SUPPORT].arrival==eta and not s.formations[SUPPORT].target.is_empty(),
        "Transit reload must not alter arrival time or destination")
    s.advance_simulation(eta-s.simulation_unix_time)
    game.enter_battle(key)
    await sync_world()
    var roster: Array = ENG.roster(s.formations[SUPPORT])
    check(roster.size()>1 and s.formations[SUPPORT].target.is_empty(),"Positive witness is a multi-counter wave at the site")
    var lane := 99
    for value in [-1,0,1]:
        if ENTRY.positions(field,roster,value).size()==roster.size():
            lane=value
            break
    if lane==99:
        printerr("Generated lane lacks a routed multi-counter witness")
        main.free()
        quit(2)
        return
    var prior := state(game,field,key)
    var block := solid_cover(field)
    await sync_world()
    check(ENTRY.positions(field,roster,lane).size()==roster.size()
        and ENTRY.positions(field,roster,lane,0,false,true).is_empty(),
        "Native-only obstruction must not be visible to the grid planner")
    var accepted := game.deploy_support(key,lane,SUPPORT)
    check(not accepted and state(game,field,key)==prior and s.battles[key].waves[SUPPORT].sector=="",
        "Physically blocked support must not change participants, roster, sector or accounting")
    if accepted:
        main.free()
        print("LIFELINE regression failures=",faults)
        quit(1)
        return
    check(game.save_game(2) and game.load_game(2),"Pending physically blocked wave can save and reload")
    s=game.game_state
    host=game.battle_hosts[key]
    field=host.field
    field.set_physics_process(false)
    game.enter_battle(key)
    var infantry: Array = field.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed())
    field.hud.select_all(infantry[0])
    field.orders.command(KEY_V)
    check(field.orders.actor==infantry[0] and state(game,field,key)==prior,"Possession does not consume pending campaign deployment")
    field.orders.command(KEY_V)
    check(field.orders.actor==null and state(game,field,key)==prior,"RTS return keeps the same pending participant and roster")
    block=solid_cover(field)
    await sync_world()
    field.hud.refresh(1.)
    field.hud.land(lane)
    field.hud.refresh(1.)
    check(state(game,field,key)==prior and field.hud.status.text.contains("Last attempt failed"),
        "Reloaded pending wave stays pending and reports its manual lane rejection")
    block.queue_free()
    await process_frame
    await sync_world()
    var stock: Array = ENTRY.positions(field,roster,lane)
    var point: Vector3 = stock[0]
    point.y=field.terrain_height_at(point)+1.2
    var single := solid_cover(field,point,Vector3(1.8,3.,1.8))
    await sync_world()
    var safe: Array = ENTRY.positions(field,roster,lane,0,false,true)
    check(safe.size()==roster.size() and safe[0]!=stock[0],"A single obstruction moves the slot without preventing the full batch")
    check(game.deploy_support(key,lane,SUPPORT),"Cleared lane admits the full waiting formation around the remaining single obstacle")
    single.queue_free()
    var after := state(game,field,key)
    check(after[0].count(SUPPORT)==1 and after[1]==prior[1]+roster.size() and after[2]==prior[2]+roster.size()
        and after.slice(3)==prior.slice(3),"Arrival is one whole formation with no repeated cost")
    var identities := []
    for i in range(prior[2],after[2]):
        identities.append(field.units[i].identity)
        if safe.size()==roster.size():
            var at: Vector3 = field.units[i].position
            var expected: Vector3 = safe[i-prior[2]]
            check(Vector2(at.x,at.z)==Vector2(expected.x,expected.z),"Committed actors occupy only accepted native-clear slots")
        check(field.units[i].team==0 and field.units[i].identity.begins_with(SUPPORT+"/"),"Correct friendly wave identity")
    check(not game.deploy_support(key,lane,SUPPORT) and state(game,field,key)==after,"Duplicate commit refused")
    check(game.save_game(3) and game.load_game(3),"Entered formation survives a second real load")
    field=game.battle_hosts[key].field
    field.set_physics_process(false)
    var restored := []
    for i in range(prior[2],field.units.size()):
        restored.append(field.units[i].identity)
    check(restored==identities and not game.deploy_support(key,lane,SUPPORT) and state(game,field,key)==after,
        "Reload neither duplicates nor loses entered support identities")
    main.free()
    print("LIFELINE regression failures=",faults," lane=",lane," counters=",roster.size())
    quit(int(faults!=0))
