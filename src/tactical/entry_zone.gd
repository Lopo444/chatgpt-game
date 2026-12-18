extends RefCounted
## Reserve a full wave atomically on the friendly side, connected to its approach.
static func positions(field, counters: Array, lane: int) -> Array:
	if lane not in [-1,0,1] or field.units.size()+counters.size()>field.unit_limit:
		return []
	var nav = field.navigation
	var slots := []
	for counter in counters:
		var grid: AStarGrid2D = nav.grids[counter.kind]
		var anchor: Vector2i = nav.nearest_open(grid,nav.to_cell(field.blue_spawn))
		var placed := false
		for step in 90:
			var cell := anchor+Vector2i(lane*9+(step%9)-4,-floori(step/9.0))
			if not grid.region.has_point(cell) or grid.is_point_solid(cell):
				continue
			var point: Vector3 = nav.to_world(cell)
			if absf(point.x)>field.battlefield_half-4 or absf(point.z)>field.battlefield_half-4 or point.z<field.battlefield_half*0.38:
				continue
			var clear := true
			for u in field.units:
				if u.alive and Vector2(point.x-u.position.x,point.z-u.position.z).length()<(28.0 if u.team==1 else 7.0):
					clear = false
					break
			for other in slots:
				if point.distance_to(other)<7.0:
					clear = false
			if clear and not grid.get_id_path(anchor,cell).is_empty():
				slots.append(point)
				placed = true
				break
		if not placed:
			return []
	return slots
