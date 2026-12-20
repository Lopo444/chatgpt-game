extends RefCounted
## Local, deterministic room occupancy. Supply physically preflighted routes
## in site-local space. This does not change cover bonuses or move units.
## A route may share the doorway, but no stationary capsule can obstruct
## another accepted actor's way out. No fixed unit count is assigned.
var _holds := {}

func plan(unit_id: int, rows: Array[Dictionary], radius: float) -> Dictionary:
	if unit_id<=0 or _holds.has(unit_id) or not is_finite(radius) or radius<=0.:
		return {}
	var ranked: Array[Dictionary] = []
	for row in rows:
		var id: Variant = row.get("id")
		var route: Variant = row.get("route")
		if not id is String or id.is_empty() or not route is PackedVector2Array or route.size()<2:
			continue
		var length := 0.
		for i in route.size():
			if not route[i].is_finite():
				length = INF
				break
			if i>0:
				length += route[i-1].distance_to(route[i])
		if is_finite(length) and length>.01:
			ranked.append({"id":id,"route":route,"length_mm":roundi(length*1000.)})
	ranked.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.id<b.id if a.length_mm==b.length_mm else a.length_mm<b.length_mm)
	for row in ranked:
		if _compatible(row,radius):
			return row.duplicate(true)
	return {}

func reserve(unit_id: int, rows: Array[Dictionary], radius: float) -> Dictionary:
	var chosen := plan(unit_id,rows,radius)
	if not chosen.is_empty():
		_holds[unit_id] = {"id":chosen.id,"route":chosen.route.duplicate(),"radius":radius}
	return chosen

## Allocate as many safe spaces as geometry supports. Invalid input is
## rejected before mutating existing holds. Valid overflow stays unassigned
## outside; the caller may choose when to try again.
func reserve_group(requests: Array[Dictionary]) -> Dictionary:
	var validated: Array[Dictionary] = []
	var seen := {}
	for request in requests:
		var id: Variant = request.get("actor_id")
		var radius: Variant = request.get("radius")
		var rows: Variant = request.get("routes")
		if not id is int or id<=0 or seen.has(id) or not (radius is float or radius is int) 				or not is_finite(float(radius)) or radius<=0. or not rows is Array:
			return {}
		var route_rows: Array[Dictionary] = []
		for row in rows:
			if not row is Dictionary:
				return {}
			route_rows.append(row)
		seen[id] = true
		validated.append({"actor_id":id,"radius":float(radius),"routes":route_rows})
	validated.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.actor_id<b.actor_id)
	var assigned := {}
	var waiting := PackedInt64Array()
	for request in validated:
		var id: int = request.actor_id
		if _holds.has(id):
			continue
		var chosen := reserve(id,request.routes,request.radius)
		if chosen.is_empty():
			waiting.append(id)
		else:
			assigned[id] = chosen
	return {"assigned":assigned,"waiting":waiting}


func release(unit_id: int) -> bool:
	return _holds.erase(unit_id)

func size() -> int:
	return _holds.size()

func _compatible(row: Dictionary, radius: float) -> bool:
	var path: PackedVector2Array = row.route
	for prior: Dictionary in _holds.values():
		if row.id==prior.id:
			return false
		var other: PackedVector2Array = prior.route
		var gap: float = radius+prior.radius+.07
		if _near_path(path[-1],other,gap) or _near_path(other[-1],path,gap):
			return false
	return true

static func _near_path(point: Vector2, path: PackedVector2Array, gap: float) -> bool:
	var clearance := gap*gap
	for i in range(1,path.size()):
		if Geometry2D.get_closest_point_to_segment(point,path[i-1],path[i]).distance_squared_to(point)<clearance:
			return true
	return false
