extends RefCounted
## Visual-only stand turn. Finish the swing even if yaw input pauses/reverses.
const STEP_TIME := .19
const START_ANGLE := .12
const HEIGHT := .105
var swing := -1
var previous_swing := -1
var age := 0.
var turn_angle := 0.
var from := Vector3.INF
var support := Vector3.INF

func clear() -> void:
	swing=-1
	previous_swing=-1
	age=0.
	turn_angle=0.
	from=Vector3.INF
	support=Vector3.INF

func advance(dt: float, yaw_delta: float, enabled: bool, feet: Array) -> void:
	if not enabled:
		clear()
		return
	if swing>=0:
		if age<STEP_TIME:
			age=minf(age+dt,STEP_TIME)
			return
		swing=-1
		turn_angle=0.
		# If the body is still turning fast, transfer weight directly to
		# the foot that just landed rather than unlocking both for a frame.
		if absf(yaw_delta)>dt*1.5 and feet[0].is_finite() and feet[1].is_finite():
			start(1-previous_swing,feet)
			return
	if absf(yaw_delta)<dt*.55:
		turn_angle=0.
		previous_swing=-1
		return
	if turn_angle*yaw_delta<0.:
		turn_angle=0.
	turn_angle+=yaw_delta
	if absf(turn_angle)<START_ANGLE or not feet[0].is_finite() or not feet[1].is_finite():
		return
	start((0 if turn_angle>0. else 1) if previous_swing<0 else 1-previous_swing,feet)

func start(side: int, feet: Array) -> void:
	swing=side
	previous_swing=side
	age=0.
	from=feet[swing]
	support=feet[1-swing]

func phase() -> float:
	return clampf(age/STEP_TIME,0.,1.)
