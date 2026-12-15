extends RefCounted
class_name TacticalBattleStatistics
var losses := [0, 0]
var infantry_losses := [0, 0]
var vehicle_losses := [0, 0]
var reinforcements_called := [0, 0]
func record_loss(team: int, kind: String) -> void:
    losses[team] += 1
    if kind == "vehicle": vehicle_losses[team] += 1
    else: infantry_losses[team] += 1
func record_reinforcement(team: int) -> void: reinforcements_called[team] += 1
func report() -> String:
    return "Losses B/R %d/%d | Vehicles %d/%d | Waves %d/%d" % [losses[0], losses[1], vehicle_losses[0], vehicle_losses[1], reinforcements_called[0], reinforcements_called[1]]
