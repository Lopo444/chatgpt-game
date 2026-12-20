extends "res://tools/live_estate_walkthrough.gd"

## Dispose the real isolated battlefield mid-crossing; no save, keepalive,
## fallback teleport, or unit binding can survive the preview's scene.
func exercise_pair(game: GameManager, field, trial, panel, _cancel: bool) -> void:
    var lead: TacticalUnit = panel.members[0]
    var rear: TacticalUnit = panel.members[1]
    var lead_id := lead.get_instance_id()
    var rear_id := rear.get_instance_id()
    var panel_id: int = panel.get_instance_id()
    var field_id: int = field.get_instance_id()
    var host_id: int = field.host.get_instance_id()
    field.orders.toggle()
    if not trial.mobility(lead) or not trial.request_door(lead):
        fail("Could not open the door before teardown.")
        return
    await physics_frame
    trial.mobility(lead)
    await physics_frame
    field.orders.leave()
    panel.action.pressed.emit()
    var crossing := false
    for i in 1400:
        await physics_frame
        if trial.overlaps_stock(lead) and trial.overlaps_stock(rear) and panel.is_physics_processing():
            crossing=true
            break
        if not panel.is_physics_processing():
            break
    if not crossing or not field.has_meta(&"estate_review_rts_motion") or game.save_game(3):
        fail("Teardown test did not reach a locked crossing with occupants.")
        return
    current_scene.queue_free()
    for i in 3:
        await process_frame
    for id: int in [lead_id,rear_id,panel_id,field_id,host_id]:
        if is_instance_id_valid(id):
            fail("Discarded estate review still owns a scene object.")
            return
    print("Estate pair teardown verified: active crossing and both actors discarded with scene.")
    quit(0)
