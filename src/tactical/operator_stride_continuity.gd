extends RefCounted
## Presentation-only continuity for the detailed operator library.
## Standing locomotion loops share stride phase; stance transitions do not.
const START_SPEED := .23
const STOP_SPEED := .11
const MAX_SAMPLE := .15
const ENTRY_SAMPLE := 1./45.
const INTERVALS := [0.,.05,.075,.125]
const ENTER_DISTANCE_SQ := [2916.,6241.,15376.]
const LEAVE_DISTANCE_SQ := [2116.,5041.,13456.]
const STANDING := [&"ops/march",&"ops/run",&"ops/dash"]

var moving := false
var band := "march"
var visible_last := false
var reentry := false
var pending := 0.
var tier := 0

func gait(speed: float, sprinting: bool) -> String:
	if not is_finite(speed):
		speed=0.
	moving=speed>(STOP_SPEED if moving else START_SPEED)
	if not moving:
		band="march"
		return ""
	if speed>(4.92 if band=="dash" else 5.3) or (sprinting and speed>4.):
		band="dash"
	elif speed>(2.85 if band=="run" else 3.1):
		band="run"
	else:
		band="march"
	return band

static func transfer_phase(previous: StringName, next: StringName, seconds: float, length: float) -> float:
	if previous==next or previous not in STANDING or next not in STANDING or length<.001 or not is_finite(seconds):
		return -1.
	return fposmod(seconds/length,1.)

func deactivate() -> void:
	reentry=false
	visible_last=false
	pending=0.

func budget(distance_squared: float, dt: float, active: bool) -> float:
	reentry=false
	if not active:
		deactivate()
		return 0.
	if not is_finite(dt) or dt<=0.:
		return 0.
	if not visible_last:
		# No accumulated time or replay from an inactive notifier interval.
		visible_last=true
		reentry=true
		pending=0.
		tier=0
		update_tier(distance_squared)
		return minf(dt,ENTRY_SAMPLE)
	update_tier(distance_squared)
	pending+=minf(dt,MAX_SAMPLE)
	if pending<INTERVALS[tier]:
		return 0.
	var sample:=minf(pending,MAX_SAMPLE)
	pending=0.
	return sample

func update_tier(distance_squared: float) -> void:
	while tier<3 and distance_squared>ENTER_DISTANCE_SQ[tier]:
		tier+=1
	while tier>0 and distance_squared<LEAVE_DISTANCE_SQ[tier-1]:
		tier-=1
