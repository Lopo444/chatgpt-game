extends RefCounted
## Grade a planted boot from local terrain, never from camera or movement state.
const FLAG := "--adaptive-foot-contacts"
const RUN := .12
const MIN_RECHECK_RISE := .022
const LEDGE_DELTA := .038

static func normal(field, at: Vector3, base_height: float) -> Vector3:
	var dx: float = field.terrain_height_at(at+Vector3.RIGHT*RUN)-base_height
	var dz: float = field.terrain_height_at(at+Vector3.BACK*RUN)-base_height
	if not is_finite(dx) or not is_finite(dz):
		return Vector3.UP
	# Flat and gently rolling ground use the previous two neighbor samples.
	# In steeper patches, compare each axis on both sides. Unlike a plane,
	# a discontinuity has strongly unequal rises on either side of a boot.
	if absf(dx)>MIN_RECHECK_RISE:
		dx=grade(dx,base_height-field.terrain_height_at(at-Vector3.RIGHT*RUN))
	if absf(dz)>MIN_RECHECK_RISE:
		dz=grade(dz,base_height-field.terrain_height_at(at-Vector3.BACK*RUN))
	return Vector3(-dx,RUN,-dz).normalized()

static func grade(front: float, back: float) -> float:
	if not is_finite(back):
		return 0.
	if absf(front-back)>LEDGE_DELTA:
		# Keep the quieter side rather than pitching a rigid boot across
		# two ledge heights. Opposite signed rises imply a ridge, not a slope.
		if front*back<=0.:
			return 0.
		return clampf(signf(front)*minf(absf(front),absf(back)),-.052,.052)
	return clampf((front+back)*.5,-.098,.098)