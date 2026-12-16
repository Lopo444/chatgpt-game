extends RefCounted
## Pure strategic records. Positions between endpoints derive from the campaign clock.
static var templates: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/formation_templates.json"))

static func reserves(countries: Dictionary) -> Dictionary:
	var result := {}
	for owner in countries:
		for kind in templates:
			var spec: Dictionary = templates[kind]
			result["formation_%s_%s" % [owner,kind]] = {
				"owner":owner, "kind":kind, "personnel":int(spec.personnel),
				"equipment":spec.equipment.duplicate(), "origin":{}, "target":{},
				"departure":0, "arrival":0}
	return result

static func xy(point: Dictionary) -> Vector2:
	return Vector2(point.longitude,point.latitude)

static func sphere(p: Vector2) -> Vector3:
	var lon := deg_to_rad(p.x)
	var lat := deg_to_rad(p.y)
	return Vector3(cos(lat)*cos(lon), sin(lat), cos(lat)*sin(lon))

static func position(group: Dictionary, now: int) -> Vector2:
	if group.origin.is_empty():
		return Vector2.INF
	var a := xy(group.origin)
	if group.target.is_empty() or now <= group.departure:
		return a
	var b := xy(group.target)
	if now >= group.arrival:
		return b
	var fraction := float(now-group.departure)/float(group.arrival-group.departure)
	var v := sphere(a).slerp(sphere(b),fraction).normalized()
	return Vector2(rad_to_deg(atan2(v.z,v.x)),rad_to_deg(asin(clampf(v.y,-1,1))))

static func order(group: Dictionary, destination: Dictionary, now: int) -> bool:
	if destination.get("adm0") != group.owner or not group.target.is_empty():
		return false
	if group.origin.is_empty():
		group.origin = destination.duplicate()
		return true
	var distance := GeographicProjection.distance_km(xy(group.origin),xy(destination))
	if not is_finite(distance) or distance < 0.01:
		return false
	group.target = destination.duplicate()
	group.departure = now
	group.arrival = now + ceili(distance*3600.0/templates[group.kind].speed_kmh)
	return true

static func advance(groups: Dictionary, now: int) -> void:
	for id in groups:
		var g: Dictionary = groups[id]
		if not g.target.is_empty() and now >= g.arrival:
			g.origin = g.target
			g.target = {}
			g.departure = 0
			g.arrival = 0

static func whole(n: Variant) -> bool:
	return typeof(n) in [TYPE_FLOAT,TYPE_INT] and is_finite(n) and n>=0 and n==floorf(n)

static func valid(data: Dictionary) -> bool:
	var groups: Variant = data.get("formations")
	if not groups is Dictionary or groups.size()!=data.military_formation_refs.size() or groups.size()!=data.countries.size()*templates.size():
		return false
	var index = null
	for id in data.military_formation_refs:
		var g: Variant = groups.get(id)
		if not g is Dictionary or not data.countries.has(g.get("owner")) or not templates.has(g.get("kind")):
			return false
		if id != "formation_%s_%s" % [g.owner,g.kind] or not whole(g.get("personnel")):
			return false
		if not g.get("equipment") is Dictionary or not whole(g.get("departure")) or not whole(g.get("arrival")):
			return false
		var spec: Dictionary = templates[g.kind]
		if g.personnel > spec.personnel or g.equipment.size()!=spec.equipment.size():
			return false
		for item in spec.equipment:
			if not whole(g.equipment.get(item)) or g.equipment[item]>spec.equipment[item]:
				return false
		for key in ["origin","target"]:
			var point: Variant = g.get(key)
			if not point is Dictionary:
				return false
			if point.is_empty():
				continue
			for axis in ["longitude","latitude"]:
				if typeof(point.get(axis)) not in [TYPE_INT,TYPE_FLOAT]:
					return false
			if index == null:
				index = preload("res://src/world/admin_index.gd").new()
			var actual: Dictionary = index.lookup(xy(point))
			if actual.is_empty() or actual.adm0 != g.owner:
				return false
			for field in ["adm0","region_id","territory_id"]:
				if actual[field]!=point.get(field):
					return false
		if g.target.is_empty():
			if g.arrival!=0 or g.departure!=0:
				return false
		elif g.origin.is_empty() or g.departure>data.simulation_unix_time or g.arrival<=data.simulation_unix_time:
			return false
		elif xy(g.origin)==xy(g.target):
			return false
	return true
