extends RefCounted
## Reports only measured locomotion. Never changes player input or movement.
const FLAG := "--fp-movement-readout"
const BLOCKED_AFTER := .38
const CLEAR_AFTER := .10
var slow_time := 0.
var moving_time := 0.
var blocked := false

func sample(posture: int, walking: bool, requested: bool, speed: float, delta: float) -> String:
	if not requested or not is_finite(speed) or not is_finite(delta) or delta < 0. or delta > .12:
		reset()
	elif speed < .16:
		moving_time=0.
		slow_time=minf(BLOCKED_AFTER,slow_time+delta)
		blocked=blocked or slow_time>=BLOCKED_AFTER
	else:
		slow_time=0.
		moving_time=minf(CLEAR_AFTER,moving_time+delta)
		if moving_time>=CLEAR_AFTER:
			blocked=false
	var stance := "Crouched" if posture==1 else ("Prone" if posture==2 else ("Walking" if walking else ""))
	if blocked:
		return "Movement blocked" if stance.is_empty() else stance+"  /  Movement blocked"
	return stance

func reset() -> void:
	slow_time=0.
	moving_time=0.
	blocked=false
