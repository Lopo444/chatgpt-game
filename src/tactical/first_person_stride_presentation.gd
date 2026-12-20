extends RefCounted
## A visual-only, bounded response for the local hands assembly.
## No camera, aiming, pose-state, movement or equipment authority.
const FLAG := "--fp-stride-presentation"
var weight := Vector2.ZERO
var last := Vector2.ZERO
var spring := Vector2.ZERO
var seeded := false

func reset() -> void:
	weight=Vector2.ZERO
	last=Vector2.ZERO
	spring=Vector2.ZERO
	seeded=false

func tick(velocity: Vector2, dt: float) -> void:
	if dt<=0.:
		return
	if dt>.10 or not velocity.is_finite():
		reset()
		return
	var local := velocity.limit_length(8.)*.125
	if not seeded:
		last=local
		seeded=true
	var step := clampf(dt,.001,.046)
	weight=weight.lerp(local,1.-exp(-13.*step))
	var accel := ((local-last)/step).limit_length(9.)/9.
	spring=spring.lerp(accel,1.-exp(-10.*step))
	last=local

func offset(sight_weight: float) -> Vector3:
	var free := 1.-clampf(sight_weight,0.,1.)
	return Vector3(-.013*weight.x-.010*spring.x,-.005*spring.y,
		.009*weight.y+.008*spring.y)*free

func cant(sight_weight: float) -> Vector3:
	var free := 1.-clampf(sight_weight,0.,1.)
	return Vector3(.022*spring.y,-.011*spring.x,-.032*weight.x-.022*spring.x)*free