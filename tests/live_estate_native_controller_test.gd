extends "res://tests/live_grade_c_cottage_test.gd"
const ESTATE := preload("res://src/tactical/generation/estate_live_entry.gd")

func run() -> void:
    OS.set_environment("FIELD_PORTABLE","1")
    var review := "--estate-review-fixture" in OS.get_cmdline_user_args()
    if review:
        Engine.set_meta(ESTATE.REVIEW_SESSION,true)
    await campaign_case()
    Engine.remove_meta(ESTATE.REVIEW_SESSION)
    print("Estate native controller failures: ",int(failed))
    quit(int(failed))

func exercise(field, _source: Dictionary) -> void:
    for i in 5:
        await physics_frame
    var trial = field.live_cottage
    if "--estate-review-fixture" not in OS.get_cmdline_user_args():
        check(not trial,"An ordinary battle does not install the isolated estate adapter")
        return
    check(trial and is_instance_valid(trial.shell) and trial.stock.name==ESTATE.ESTATE_NAME,
        "Staged the exact estate on normal field entry")
    if not trial:
        return
    for unit: TacticalUnit in field.units:
        if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            actor = unit
            break
    check(actor!=null,"Uses one ordinary deployed infantry")
    if not actor:
        return
    var standoff: Vector3 = trial.find_yard(actor)
    check(standoff.is_finite(),"Safe, checked exterior foothold")
    if not standoff.is_finite():
        return
    var entry_z: float = trial.profile_size().z*.5
    var old_mask := actor.collision_mask
    var old_mode := actor.motion_mode
    actor.global_position = standoff
    field.hud.select_all(actor)
    toggle(field)
    field.orders.yaw = trial.stock.global_rotation.y
    var closed := await drive_live(field,trial,Vector2(0.,-1.),entry_z-.45,90)
    check(not closed.reached and trial.mobility(actor) and not trial._leaves[0].is_open
        and not trial._leaves[1].is_open,"Closed pair stops ordinary first-person movement")
    var clear := await drive_live(field,trial,Vector2(0.,1.),entry_z+1.23,70)
    check(clear.reached,"Step back from the occupied doorway before opening")
    field.direct.captured = true
    var e := InputEventKey.new()
    e.keycode = KEY_E
    e.pressed = true
    check(field.direct.handle(e) and trial.pending_door_actor==actor,"Normal E input requests the estate pair")
    await physics_frame
    trial.mobility(actor)
    await physics_frame
    check(trial._leaves[0].is_open and trial._leaves[1].is_open,"Normal E opens both leaves")
    var inside := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.55)
    check(inside.reached and inside.max_step<.13,"Normal first-person capsule enters and advances into the estate")
    var data: Dictionary = field.snapshot_field()
    var packed: Array = data.units[actor.tactical_id-1].pos
    var saved := Vector3(packed[0],packed[1],packed[2])
    var exterior: Vector3 = trial.stock.to_local(actor.get_parent_node_3d().to_global(saved))
    check(exterior.z>entry_z+1.,"Isolated review writes a safe exterior position with no new snapshot format")
    var exit_walk := await drive_live(field,trial,Vector2(0.,1.),entry_z+2.40)
    check(exit_walk.reached and exit_walk.max_step<.13 and not trial.overlaps_stock(actor),
        "Normal first-person controller can also reverse out to native yard")
    var entered_again := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.55)
    check(entered_again.reached,"Player can reenter before leaving to RTS")
    field.orders.leave()
    check(not actor.possessed and not trial.overlaps_stock(actor) and actor.collision_mask==old_mask
        and actor.motion_mode==old_mode and not actor.get_collision_exceptions().has(trial.stock),
        "Leaving first person restores the stock actor and places it safely outside")
    actor.global_position = standoff
    field.hud.select_all(actor)
    toggle(field)
    field.orders.yaw = trial.stock.global_rotation.y
    var back_in := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.55)
    check(back_in.reached,"Second ingress works")
    trial.retire(trial.stock)
    await physics_frame
    check(not trial.overlaps_stock(actor) and actor.collision_mask==old_mask and trial.stock.collision_layer==1
        and not is_instance_valid(trial.shell),"Retiring the estate safely restores original collision and evacuates the actor")
    var restored_art := false
    for node in trial.stock.get_children():
        if node is MeshInstance3D and node.get_meta("rural_facade_id","")=="v1/estate_cottage" and node.visible:
            restored_art = true
    check(restored_art,"Retiring restores the untouched stock facade")
    field.orders.leave()
