extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var errors := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, what: String) -> void:
    if not ok:
        errors += 1
        printerr(what)

func read_input(field, code: Key) -> void:
    var e := InputEventKey.new()
    e.keycode=code
    e.pressed=true
    if not field.direct.handle(e):
        field._unhandled_input(e)

func click_move(field, lead: TacticalUnit) -> bool:
    var start := lead.position
    field.camera.global_position=start+Vector3.UP*36.
    field.camera.look_at(start,Vector3.FORWARD)
    for offset in [Vector3(18,0,0),Vector3(-18,0,0),Vector3(0,0,-18),Vector3(0,0,18)]:
        var p: Vector3 = start+offset
        p.y=field.terrain_height_at(p)
        var e := InputEventMouseButton.new()
        e.button_index=MOUSE_BUTTON_RIGHT
        e.pressed=true
        e.position=field.camera.unproject_position(p)
        field._unhandled_input(e)
        if lead.path_index<lead.path.size():
            return true
    return false

func run() -> void:
    root.size = Vector2i(1280,720)
    var f = FIELD.instantiate()
    f.map_size="small"
    f.map_seed=81210
    root.add_child(f)
    f.set_process(false)
    f.set_physics_process(false)
    await process_frame
    var group: Array = f.units.filter(func(u): return u.team==0 and u.kind=="infantry").slice(0,2)
    f.hud.select_group(group)
    var u: TacticalUnit = group[0]
    var buddy: TacticalUnit = group[1]
    if not click_move(f,u):
        f.free()
        printerr("Relay could not click a real route")
        quit(2)
        return
    if u.path.size()>2:
        u.path_index=1
    var remaining := u.path.slice(u.path_index)
    var serial := u.movement_serial
    var buddy_path := buddy.path.duplicate()
    read_input(f,KEY_V)
    expect(f.orders.actor==u and u.path.is_empty(),"Direct control does not follow the old route underneath the player")
    var snapshot: Dictionary = f.snapshot_field()
    var row: Dictionary = snapshot.units[u.tactical_id-1]
    expect(row.path.size()==remaining.size() and row.task=="Advance","Save during a stationary peek retains the same plain order")
    f.direct.focus(false)
    f.direct.focus(true)
    expect(f.orders.actor==u and u.path.is_empty() and f.snapshot_field().units[u.tactical_id-1].path==row.path,
        "Focus churn does not end control or consume the parked route")
    read_input(f,KEY_V)
    expect(f.orders.actor==null and u.path==remaining and u.path_index==0 and u.movement_serial==serial,
        "Hands-off V return must resume the same remaining route once")
    expect(buddy.path==buddy_path and f.selected==group,"Squadmate keeps original path and selection")
    expect(f.navigation.by_unit.has(u.tactical_id),"Resumed route has a current reservation")

    read_input(f,KEY_V)
    f.orders.drive(Vector2(0,-1),Vector2(root.size)*.5,false)
    f.direct.focus(false)
    f.direct.focus(true)
    read_input(f,KEY_V)
    expect(u.path.is_empty() and not f.navigation.by_unit.has(u.tactical_id),"A manual drive cancels the parked route through focus loss")

    expect(click_move(f,u),"Reissue the ordinary ground move")
    read_input(f,KEY_V)
    f.navigation.revision+=1
    read_input(f,KEY_V)
    expect(u.path.is_empty(),"A changed route grid cannot restore an older approval")

    expect(click_move(f,u),"Reissue before explicit Stop")
    read_input(f,KEY_V)
    f.hud.stop_units()
    read_input(f,KEY_V)
    expect(u.path.is_empty(),"Explicit Stop must cancel an otherwise eligible parked route")

    var reloaded = FIELD.instantiate()
    reloaded.map_size="small"
    reloaded.map_seed=81210
    root.add_child(reloaded)
    reloaded.set_process(false)
    reloaded.set_physics_process(false)
    reloaded.restore_field(snapshot)
    var restored: TacticalUnit = reloaded.units[u.tactical_id-1]
    expect(restored.path==remaining and not restored.possessed and not reloaded.orders.actor,
        "An ordinary reload reconstructs the RTS path, not direct-input state")
    reloaded.free()
    f.free()
    print("Relay ordinary handoff errors=",errors)
    quit(0 if errors==0 else 1)
