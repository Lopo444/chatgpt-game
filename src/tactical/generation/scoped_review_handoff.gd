extends "res://src/tactical/command_mode.gd"
## Manual leave guard for explicitly isolated building reviews only.
const YARD_BLOCKED := "Yard blocked. Wait for a clear spot or walk outside."

func leave(play_cue := false) -> void:
    var review = field.live_cottage
    if play_cue and actor and is_instance_valid(review) and actor.is_inside_tree() \
            and field.is_inside_tree() and not field.is_queued_for_deletion() \
            and actor.deployed() and actor.possessed and review.actor==actor \
            and review.overlaps_stock(actor) and not review.find_yard(actor).is_finite():
        field.direct.clear_input()
        field.direct.hint(YARD_BLOCKED)
        return
    super.leave(play_cue)
