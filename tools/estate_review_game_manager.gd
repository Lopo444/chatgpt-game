extends "res://src/core/game_manager.gd"
## Only the disposable estate walkthrough replaces its own GameManager script.
const LIVE := preload("res://src/tactical/generation/estate_live_entry.gd")
const SAVE_PROMPT := "Step outside or return to RTS before saving the estate review."

static func indoors(field) -> bool:
    if not is_instance_valid(field):
        return false
    var profile = field.live_cottage
    if not is_instance_valid(profile) or profile.get_script()!=LIVE:
        return false
    var actor: CharacterBody3D = profile.actor
    return is_instance_valid(actor) and actor.is_inside_tree() and profile.overlaps_stock(actor)

func save_game(slot: int) -> bool:
    for key in battle_hosts:
        var host = battle_hosts[key]
        if is_instance_valid(host) and (indoors(host.field) or host.field.has_meta(&"estate_review_rts_motion")):
            # Stop before vanilla snapshots/playback are mutated; never
            # serialize an unchecked indoor-to-outdoor position while paused.
            game_error.emit(SAVE_PROMPT)
            return false
    return super.save_game(slot)


func load_game(slot: int) -> bool:
    for key in battle_hosts:
        var host = battle_hosts[key]
        if is_instance_valid(host) and host.field.has_meta(&"estate_review_rts_motion"):
            game_error.emit(SAVE_PROMPT)
            return false
    return super.load_game(slot)
