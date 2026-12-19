extends RefCounted

static func soil_lane(f) -> Vector3:
	var t = f.terrain_services
	# Find an unobstructed walk across soil, including both crater rims.
	var p := Vector3.INF
	for z in range(-40,41,4):
		for x in range(-76,77,4):
			var candidate: Vector3 = f.navigation.to_world(f.navigation.to_cell(Vector3(x,0,z)))
			if not t.plan.clear(Vector2(candidate.x,candidate.z),5.) or t._slope_at(candidate)>.025:
				continue
			if not f.obstacles.any(func(o):return o.position.distance_to(candidate)<o.radius+11):
				p = candidate
				break
		if p.is_finite():
			break
	assert(p.is_finite())
	return p
